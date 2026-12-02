import SwiftUI

/// Telas abertas em folha (a raiz as apresenta e recarrega pareamento e cofres ao fechar).
enum Folha: Identifiable, Equatable {
    case qr, novoCofre, diario, digitar, ajustes
    case nota(UUID)

    var id: String {
        switch self {
        case .qr: return "qr"
        case .novoCofre: return "novoCofre"
        case .diario: return "diario"
        case .digitar: return "digitar"
        case .ajustes: return "ajustes"
        case .nota(let u): return "nota-\(u.uuidString)"
        }
    }
}

struct FolhaView: View {
    let folha: Folha
    @ObservedObject var recorder: Recorder

    var body: some View {
        Group {
            switch folha {
            case .qr: QRView()
            case .novoCofre: NovoCofreView()
            case .diario: NavigationStack { DiarioView(recorder: recorder) }
            case .digitar: DigitarView()
            case .ajustes: AjustesView()
            case .nota(let id): NotaPorId(id: id, recorder: recorder)
            }
        }
        .interactiveDismissDisabled(recorder.gravando)  // gravando um complemento: só fecha parando
    }
}

// MARK: Peças comuns das telas em folha

/// Fundo + cabeçalho com título e botão de fechar (ou voltar, quando a tela foi empurrada).
struct TelaFolha<Conteudo: View>: View {
    @Environment(\.colorScheme) private var esquema
    @Environment(\.dismiss) private var fechar
    let titulo: String
    var voltar = false
    @ViewBuilder let conteudo: () -> Conteudo

    var body: some View {
        let p = esquema.paleta
        ZStack {
            p.bg.color.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    if voltar {
                        Button { fechar() } label: { Icone("chevron.left").frame(width: 44, height: 44) }
                            .accessibilityLabel("Voltar")
                    }
                    Text(titulo).font(.display(24, relativeTo: .title2)).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                    if !voltar {
                        Button { fechar() } label: { Icone("xmark").frame(width: 44, height: 44) }
                            .accessibilityLabel("Fechar")
                    }
                }
                .foregroundStyle(p.text.color)
                .padding(.horizontal, 18).padding(.top, 8)
                conteudo()
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Etiqueta selecionável (cofre, filtro).
struct Chip: View {
    @Environment(\.colorScheme) private var esquema
    let titulo: String
    let ativo: Bool
    let acao: () -> Void

    var body: some View {
        let p = esquema.paleta
        Button(action: acao) {
            Text(titulo).font(.display(12, relativeTo: .caption))
                .foregroundStyle(ativo ? p.text.color : p.text2.color)
                .padding(.horizontal, 9).frame(minHeight: 44)
                .etiqueta(borda: ativo ? p.text.color : p.line.color)
        }
        .accessibilityAddTraits(ativo ? .isSelected : [])
    }
}

extension View {
    /// Botão secundário: contorno fino, sem preenchimento (o botão principal turquesa é só um por tela).
    func contorno(_ p: Palette) -> some View {
        self.font(.display(14, relativeTo: .callout))
            .foregroundStyle(p.text.color)
            .padding(.horizontal, 14).frame(minHeight: 44)
            .etiqueta(borda: p.text.color)
    }
}
