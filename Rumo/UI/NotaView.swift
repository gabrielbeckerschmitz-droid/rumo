import AVFoundation
import SwiftData
import SwiftUI

/// Nota: resumo, números, banner "Mover", complemento por áudio ou texto.
struct NotaView: View {
    @Environment(\.colorScheme) private var esquema
    @Environment(\.modelContext) private var ctx
    let item: Item
    @ObservedObject var recorder: Recorder
    @State private var movido = false
    @State private var escrevendo = false
    @State private var texto = ""
    @State private var aviso: String?

    var body: some View {
        let p = esquema.paleta
        TelaFolha(titulo: "Nota", voltar: true) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 6) {
                        etiqueta(item.estado.rotulo, p)
                        etiqueta(item.cofre, p)
                        if let t = item.tipo, !t.isEmpty { etiqueta(t, p) }
                    }
                    Text(Diario.titulo(item)).font(.display(26, relativeTo: .title)).foregroundStyle(p.text.color)
                    Text("\(DiarioView.dia(item.criadoEm)) · \(HomeView.hora(item.criadoEm))")
                        .font(.text(13, .medium, relativeTo: .footnote)).foregroundStyle(p.text2.color)
                    HStack(spacing: 10) {
                        numero("Duração", Stats.duracao(item.duracaoS), p)
                        numero("Pontos", "\(item.pontos)", p)
                        numero("Em aberto", "\(item.emAberto)", p)
                    }
                    if let r = item.resumo, !r.isEmpty {
                        Text(r).font(.text(16, relativeTo: .body)).foregroundStyle(p.text.color)
                    } else if item.estado != .erro {
                        Text("O resumo aparece quando o PC processar esta nota.")
                            .font(.text(15, relativeTo: .body)).foregroundStyle(p.text2.color)
                    }
                    if let e = item.erroTexto, !e.isEmpty {
                        HStack(alignment: .top, spacing: 10) { Icone("exclamationmark.triangle"); Text(e).font(.text(14, relativeTo: .callout)) }
                            .foregroundStyle(p.text.color).padding(12).etiqueta(borda: p.text.color)
                    }
                    if let destino = Pedidos.sugestaoMover(item), !movido { banner(destino, p) }
                    if escrevendo { campoTexto(p) } else if !recorder.gravando {
                        Button("Complementar por texto") { escrevendo = true }.contorno(p)
                    }
                    if let aviso { Text(aviso).font(.text(13, .medium, relativeTo: .footnote)).foregroundStyle(p.text.color) }
                }
                .padding(18)
            }
            if recorder.gravando {
                Text(Stats.cronometro(recorder.decorrido)).font(.display(28, .heavy, relativeTo: .title))
                    .foregroundStyle(esquema.destaque).monospacedDigit().padding(.bottom, 6)
            }
            FaixaPrincipal(recorder.gravando ? "Parar e guardar" : "Complementar com novo áudio",
                           acao: { Task { await alternarAudio() } }) {
                recorder.gravando ? AnyView(Rectangle().frame(width: 18, height: 18)) : AnyView(Icone("mic"))
            }
        }
    }

    private func etiqueta(_ t: String, _ p: Palette) -> some View {
        Text(t).font(.display(10, relativeTo: .caption2)).tracking(0.8).foregroundStyle(p.text2.color)
            .padding(.horizontal, 6).padding(.vertical, 3).etiqueta(borda: p.line.color)
    }

    private func numero(_ r: String, _ v: String, _ p: Palette) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Rotulo(r)
            Text(v).font(.display(22, .heavy, relativeTo: .title3)).foregroundStyle(p.text.color).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading).cartao(p, padding: 12)
    }

    private func banner(_ destino: String, _ p: Palette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Você falou da \(destino). Mover a nota para lá?").font(.text(15, .medium, relativeTo: .callout))
                .foregroundStyle(p.text.color)
            Button("Mover para \(destino)") { mover(destino) }.contorno(p)
        }
        .frame(maxWidth: .infinity, alignment: .leading).cartao(p)
    }

    private func campoTexto(_ p: Palette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TextEditor(text: $texto).font(.text(16, relativeTo: .body)).scrollContentBackground(.hidden)
                .foregroundStyle(p.text.color).frame(minHeight: 110).padding(8)
                .background(p.card.color, in: RoundedRectangle(cornerRadius: Theme.Radius.cartao))
            HStack {
                Button("Enviar complemento") { enviarTexto() }.contorno(p)
                Button("Cancelar") { escrevendo = false; texto = "" }.font(.text(14, .medium, relativeTo: .callout))
                    .foregroundStyle(p.text2.color).frame(minHeight: 44)
            }
        }
    }

    // MARK: Ações

    private func mover(_ destino: String) {
        do {
            try Pedidos.guardar(Pedidos.mover(notaId: item.notaId, destino: destino), em: ctx)
            movido = true
            aviso = "Pedido enviado. O PC move a nota no próximo ciclo."
        } catch { aviso = error.localizedDescription }
    }

    private func enviarTexto() {
        let t = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        do {
            try Pedidos.guardar(Pedidos.complemento(notaId: item.notaId, texto: t), em: ctx)
            escrevendo = false
            texto = ""
            aviso = "Complemento guardado. Segue para o PC assim que houver internet."
        } catch { aviso = error.localizedDescription }
    }

    private func alternarAudio() async {
        if recorder.gravando {
            do {
                try recorder.stopAvulso { m4a, seg in
                    try Pedidos.guardar(Pedidos.complemento(notaId: item.notaId, audio: m4a, duracaoS: seg), em: ctx)
                }
                aviso = "Complemento guardado. Segue para o PC assim que houver internet."
            } catch { aviso = error.localizedDescription }
            return
        }
        if AVAudioApplication.shared.recordPermission == .undetermined { _ = await AVAudioEngineRecorder.pedirPermissao() }
        if AVAudioApplication.shared.recordPermission == .denied {
            aviso = "Libere o microfone em Ajustes > Rumo para gravar."
            return
        }
        aviso = nil
        do { try recorder.startAvulso(cofre: item.cofre) } catch { aviso = error.localizedDescription }
    }
}
