import SwiftData
import SwiftUI

/// Diário: todas as notas, por dia, com filtro por cofre.
struct DiarioView: View {
    @Environment(\.colorScheme) private var esquema
    @Query(sort: \Item.criadoEm, order: .reverse) private var itens: [Item]
    @ObservedObject var recorder: Recorder
    @State private var filtro: String?

    var body: some View {
        let p = esquema.paleta
        TelaFolha(titulo: "Diário") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Chip(titulo: "Todos", ativo: filtro == nil) { filtro = nil }
                    ForEach(Diario.cofres(itens), id: \.self) { c in
                        Chip(titulo: c, ativo: filtro == c) { filtro = c }
                    }
                }
                .padding(.horizontal, 18)
            }
            .padding(.vertical, 10)
            let grupos = Diario.agrupar(itens, cofre: filtro)
            if grupos.isEmpty {
                Text("Nenhuma nota ainda.").font(.text(15, relativeTo: .body)).foregroundStyle(p.text2.color)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(18)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(grupos, id: \.dia) { g in
                            HStack {
                                Text(Self.dia(g.dia)).font(.display(15, relativeTo: .subheadline))
                                Spacer()
                                Text(g.rotulo).font(.text(12, .medium, relativeTo: .caption)).foregroundStyle(p.text2.color)
                            }
                            .foregroundStyle(p.text.color)
                            .padding(.top, 18).padding(.bottom, 6)
                            ForEach(g.itens, id: \.notaId) { i in linha(i, p) }
                        }
                    }
                    .padding(.horizontal, 18).padding(.bottom, 24)
                }
            }
        }
    }

    private func linha(_ i: Item, _ p: Palette) -> some View {
        NavigationLink {
            NotaView(item: i, recorder: recorder)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Text(HomeView.hora(i.criadoEm)).font(.text(13, .medium, relativeTo: .footnote))
                    .foregroundStyle(p.text2.color).monospacedDigit().frame(width: 44, alignment: .leading)
                VStack(alignment: .leading, spacing: 4) {
                    Text(Diario.titulo(i)).font(.display(16, relativeTo: .headline)).foregroundStyle(p.text.color)
                        .multilineTextAlignment(.leading).lineLimit(2)
                    HStack(spacing: 8) {
                        Text(i.estado.rotulo).font(.display(10, relativeTo: .caption2)).tracking(0.8)
                            .foregroundStyle(i.estado == .erro ? p.text.color : p.text2.color)
                            .padding(.horizontal, 6).padding(.vertical, 3)
                            .etiqueta(borda: i.estado == .erro ? p.text.color : p.line.color)
                        Text(i.cofre).font(.text(12, relativeTo: .caption)).foregroundStyle(p.text2.color).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) { Rectangle().fill(p.line.color).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    static func dia(_ d: Date, agora: Date = Date()) -> String {
        let c = Calendar.current
        if c.isDate(d, inSameDayAs: agora) { return "Hoje" }
        if let ontem = c.date(byAdding: .day, value: -1, to: agora), c.isDate(d, inSameDayAs: ontem) { return "Ontem" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "EEE, d 'de' MMMM"
        return f.string(from: d).capitalized(with: f.locale)
    }
}
