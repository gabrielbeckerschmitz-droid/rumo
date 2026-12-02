import SwiftUI

/// Ajustes: sincronizar, QR, retenção, tema, nome e sobre.
struct AjustesView: View {
    @Environment(\.colorScheme) private var esquema
    @Environment(\.scenePhase) private var fase
    private let prefs = Prefs.shared
    @Environment(.cobrirPrivacidade) private var cobrir
    @AppStorage("tema") private var tema = "escuro"
    @AppStorage("retencaoDias") private var dias = 30
    @State private var sincronizando = false
    @State private var resultado: String?
    @State private var mostrarQR = false

    var body: some View {
        let p = esquema.paleta
        TelaFolha(titulo: "Ajustes") {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    bloco("Sincronização", p) {
                        Button(sincronizando ? "Sincronizando…" : "Sincronizar agora") { Task { await sincronizar() } }
                            .contorno(p).disabled(sincronizando)
                        if let resultado { Text(resultado).font(.text(13, .medium, relativeTo: .footnote)).foregroundStyle(p.text2.color) }
                    }
                    bloco("Pareamento com o PC", p) {
                        Button("Ler QR de novo") { mostrarQR = true }.contorno(p)
                    }
                    bloco("Retenção de áudio", p) {
                        Stepper(value: $dias, in: 1...365) {
                            Text("\(dias) \(dias == 1 ? "dia" : "dias")").font(.text(16, .medium, relativeTo: .body)).foregroundStyle(p.text.color)
                        }
                        Text("O áudio de uma nota já processada é apagado do aparelho depois deste prazo. O texto continua no Diário.")
                            .font(.text(13, relativeTo: .footnote)).foregroundStyle(p.text2.color)
                    }
                    bloco("Tema", p) {
                        Picker("Tema", selection: $tema) {
                            Text("Escuro").tag("escuro")
                            Text("Claro").tag("claro")
                            Text("Sistema").tag("sistema")
                        }
                        .pickerStyle(.segmented)
                    }
                    bloco("Seu nome", p) {
                        TextField("Como o Rumo deve te chamar", text: Binding(get: { prefs.nome }, set: { prefs.definirNome($0) }))
                            .font(.text(16, relativeTo: .body)).foregroundStyle(p.text.color).textContentType(.givenName)
                            .padding(12).background(p.card.color, in: RoundedRectangle(cornerRadius: Theme.Radius.cartao))
                    }
                    bloco("Sobre", p) {
                        Text("Rumo · by NORTEA").font(.display(16, relativeTo: .headline)).foregroundStyle(p.text.color)
                        Text("Versão \(Self.versao)").font(.text(13, relativeTo: .footnote)).foregroundStyle(p.text2.color)
                    }
                }
                .padding(18)
            }
        }
        .sheet(isPresented: $mostrarQR) {
            QRView().comCapa(cobrir || fase != .active)  // a folha interna fica acima da capa da raiz
        }
    }

    private func bloco<C: View>(_ titulo: String, _ p: Palette, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) { Rotulo(titulo); c() }
    }

    private func sincronizar() async {
        sincronizando = true
        resultado = nil
        await Sync.shared.run()
        sincronizando = false
        resultado = Sync.shared.ultimoErro ?? "Sincronizado às \(Relogio.hora(Date()))."
    }

    static var versao: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "?") (\(i?["CFBundleVersion"] as? String ?? "?"))"
    }
}
