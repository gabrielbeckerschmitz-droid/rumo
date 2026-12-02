import SwiftData
import SwiftUI

/// Digitar nota: texto + cofre; vira um Item `nota_texto` (estado .gravado) que o Sync envia.
struct DigitarView: View {
    @Environment(\.colorScheme) private var esquema
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var fechar
    @AppStorage(Recorder.chaveUltimoCofre) private var ultimoCofre = ""
    @State private var texto = ""
    @State private var cofres = Destinos.carregarComPendentes()
    @State private var escolhido: String?
    @State private var erro: String?

    private var cofre: String? { escolhido ?? cofres.first { $0.nome == ultimoCofre }?.nome ?? cofres.first?.nome }

    var body: some View {
        let p = esquema.paleta
        TelaFolha(titulo: "Digitar nota") {
            VStack(alignment: .leading, spacing: 0) {
                Rotulo("Cofre").padding(.horizontal, 18).padding(.top, 14)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(cofres, id: \.nome) { c in Chip(titulo: c.nome, ativo: c.nome == cofre) { escolhido = c.nome } }
                    }
                    .padding(.horizontal, 18)
                }
                .padding(.vertical, 8)
                TextEditor(text: $texto)
                    .font(.text(16, relativeTo: .body))
                    .scrollContentBackground(.hidden)
                    .foregroundStyle(p.text.color)
                    .padding(10)
                    .background(p.card.color, in: RoundedRectangle(cornerRadius: Theme.Radius.cartao))
                    .padding(.horizontal, 18)
                    .frame(maxHeight: .infinity)
                if let erro {
                    Text(erro).font(.text(13, relativeTo: .footnote)).foregroundStyle(p.text.color).padding(18)
                } else if cofres.isEmpty {
                    Text("Ainda não recebi a lista de cofres do PC. Sincronize e tente de novo.")
                        .font(.text(13, relativeTo: .footnote)).foregroundStyle(p.text2.color).padding(18)
                }
                FaixaPrincipal("Guardar nota", acao: guardar) { Icone("checkmark") }
                    .opacity(pronto ? 1 : 0.5).disabled(!pronto).padding(.top, 12)
            }
        }
    }

    private var pronto: Bool { cofre != nil && !texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func guardar() {
        guard let cofre, let item = Pedidos.itemTexto(texto, cofre: cofre) else { return }
        ctx.insert(item)
        do { try ctx.save() } catch {
            ctx.delete(item)
            erro = "Não consegui guardar a nota. Tente de novo."
            return
        }
        ultimoCofre = cofre
        Task { await Sync.shared.run() }
        fechar()
    }
}
