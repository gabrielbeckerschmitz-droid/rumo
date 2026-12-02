import SwiftUI
import SwiftData

struct NotaPorId: View {
    @Query private var itens: [Item]
    @ObservedObject var recorder: Recorder

    init(id: UUID, recorder: Recorder) {
        self.recorder = recorder
        let predicado = #Predicate<Item> { $0.notaId == id }
        _itens = Query(filter: predicado)
    }

    var body: some View {
        if let item = itens.first {
            NotaView(item: item, recorder: recorder)
        } else {
            TelaFolha(titulo: "Nota não encontrada", voltar: true) {
                Text("Esta nota não existe ou foi removida.").padding(18).foregroundStyle(.secondary)
            }
        }
    }
}
