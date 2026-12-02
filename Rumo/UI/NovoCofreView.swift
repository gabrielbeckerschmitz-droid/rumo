import SwiftData
import SwiftUI

/// "+ Novo cofre": pede o cofre ao PC (Pedido novo_cofre) e já mostra na lista local como "aguardando o PC".
struct NovoCofreView: View {
    @Environment(\.colorScheme) private var esquema
    @Environment(\.modelContext) private var ctx
    @State private var nome = ""
    @State private var cliente = false
    @State private var erro: String?
    @State private var criado: String?

    var body: some View {
        let p = esquema.paleta
        TelaFolha(titulo: "Novo cofre") {
            VStack(alignment: .leading, spacing: 16) {
                if let criado {
                    Text("\(criado) · aguardando o PC").font(.display(18, relativeTo: .headline)).foregroundStyle(p.text.color)
                    Text("Abra a pasta como cofre no Obsidian do PC uma vez.")
                        .font(.text(15, relativeTo: .body)).foregroundStyle(p.text2.color)
                    Spacer()
                } else {
                    Rotulo("Nome")
                    TextField("Nome do cofre", text: $nome)
                        .font(.text(16, relativeTo: .body)).foregroundStyle(p.text.color)
                        .autocorrectionDisabled()
                        .padding(12).background(p.card.color, in: RoundedRectangle(cornerRadius: Theme.Radius.cartao))
                    Toggle(isOn: $cliente) { Text("É de um cliente?").font(.text(16, .medium, relativeTo: .body)) }
                        .foregroundStyle(p.text.color).tint(esquema.destaque)
                    if let erro { Text(erro).font(.text(13, relativeTo: .footnote)).foregroundStyle(p.text.color) }
                    Text("Depois de criado, abra a pasta como cofre no Obsidian do PC uma vez.")
                        .font(.text(13, relativeTo: .footnote)).foregroundStyle(p.text2.color)
                    Spacer()
                    FaixaPrincipal("Criar cofre", acao: criar) { Icone("plus") }
                        .padding(.horizontal, -18)
                }
            }
            .padding(18)
        }
    }

    private func criar() {
        do {
            let n = try Pedidos.nomeCofre(nome, existentes: Destinos.carregarComPendentes())
            try Pedidos.guardar(Pedidos.novoCofre(nome: n, cliente: cliente), em: ctx)
            Destinos.guardarPendentes(Destinos.pendentes() + [Cofre(nome: n, cliente: cliente)])
            criado = n
            erro = nil
        } catch {
            erro = error.localizedDescription
        }
    }
}
