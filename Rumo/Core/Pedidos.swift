import CryptoKit
import Foundation
import SwiftData

/// Agrupamento do Diário (função pura; a UI só desenha).
enum Diario {
    struct Grupo {
        let dia: Date  // início do dia
        let itens: [Item]  // mais recente primeiro
        var minutos: Int { Int((Double(itens.reduce(0) { $0 + $1.duracaoS }) / 60).rounded()) }
        var rotulo: String { "\(itens.count) \(itens.count == 1 ? "nota" : "notas") · \(minutos) min" }
    }

    /// Cofres que aparecem nas notas, em ordem alfabética (chips do filtro).
    static func cofres(_ itens: [Item]) -> [String] { Array(Set(itens.map(\.cofre))).sorted() }

    /// Dias do mais novo ao mais antigo; `cofre` nil = todos.
    static func agrupar(_ itens: [Item], cofre: String?, calendario: Calendar = Stats.calendarioPadrao) -> [Grupo] {
        let filtrados = itens.filter { cofre == nil || $0.cofre == cofre }
        let porDia = Dictionary(grouping: filtrados) { calendario.startOfDay(for: $0.criadoEm) }
        return porDia.keys.sorted(by: >).map { Grupo(dia: $0, itens: porDia[$0]!.sorted { $0.criadoEm > $1.criadoEm }) }
    }
}

extension Diario {
    static func titulo(_ i: Item) -> String {
        if let t = i.titulo, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return t }
        if let t = i.texto, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return t }
        return i.duracaoS > 0 ? "Gravação de \(Stats.duracao(i.duracaoS))" : "Nota sem título"
    }
}

/// Mensagens que não são nota (mover, complemento, novo_cofre) e regras das telas de B6b. Funções puras, exceto `guardar`.
enum Pedidos {
    struct Erro: Error, LocalizedError, Equatable { let errorDescription: String? }

    private static func msg(_ corpo: Msg.Corpo, _ agora: Date) -> Msg {
        Msg(id: ID(UUID()), criadoEm: Instante(agora), corpo: corpo)
    }

    static func mover(notaId: UUID, destino: String, agora: Date = Date()) -> Msg {
        msg(.mover(Mover(notaId: ID(notaId), destino: destino)), agora)
    }

    static func complemento(notaId: UUID, audio: Data, duracaoS: Int, agora: Date = Date()) -> Msg {
        msg(.complemento(Complemento(notaId: ID(notaId), complementoId: ID(UUID()), audio: audio, duracaoS: duracaoS, texto: nil)), agora)
    }

    static func complemento(notaId: UUID, texto: String, agora: Date = Date()) -> Msg {
        msg(.complemento(Complemento(notaId: ID(notaId), complementoId: ID(UUID()), audio: nil, duracaoS: nil, texto: texto)), agora)
    }

    static func novoCofre(nome: String, cliente: Bool, agora: Date = Date()) -> Msg {
        msg(.novoCofre(NovoCofre(nome: nome, cliente: cliente)), agora)
    }

    /// Cofre sugerido pelo PC, só se for outro que o atual (banner "Mover a nota para lá?").
    static func sugestaoMover(_ item: Item) -> String? {
        guard let s = item.clienteSugerido, !s.isEmpty, s != item.cofre else { return nil }
        return s
    }

    /// Mesmas regras do PC (`vault.create_vault`): sem caracteres proibidos no Windows, "..", ponto no fim ou nome repetido.
    static func nomeCofre(_ bruto: String, existentes: [Cofre]) throws -> String {
        let nome = bruto.trimmingCharacters(in: .whitespacesAndNewlines)
        let proibidos = Set("<>:\"/\\|?*".unicodeScalars)
        if nome.isEmpty { throw Erro(errorDescription: "Dê um nome ao cofre.") }
        if nome.unicodeScalars.contains(where: { proibidos.contains($0) || $0.value < 32 || $0.value == 127 })
            || nome.contains("..") || nome.hasSuffix(".") {
            throw Erro(errorDescription: "O nome não pode ter / \\ : * ? \" < > |, \"..\" nem terminar com ponto.")
        }
        if existentes.contains(where: { $0.nome.caseInsensitiveCompare(nome) == .orderedSame }) {
            throw Erro(errorDescription: "Já existe um cofre com esse nome.")
        }
        return nome
    }

    /// Nota digitada: sem áudio, estado `.gravado` (o Sync envia como `nota_texto`). Vazia = nil.
    static func itemTexto(_ texto: String, cofre: String, agora: Date = Date()) -> Item? {
        let t = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        let i = Item(notaId: UUID(), cofre: cofre, criadoEm: agora, duracaoS: 0, estado: .gravado)
        i.texto = t
        return i
    }

    /// Gravações e pedidos que ainda não saíram do aparelho (cifrados com a chave atual).
    static func naoEnviados(_ itens: [Item], pedidos: Int) -> Int {
        itens.filter { $0.estado == .gravado || $0.estado == .aguardandoInternet }.count + pedidos
    }

    static func avisoTrocaChave(_ n: Int) -> String {
        n == 1
            ? "Há 1 gravação ainda não enviada. Envie-a antes de trocar a chave, senão o PC não vai conseguir abri-la."
            : "Há \(n) gravações ainda não enviadas. Envie-as antes de trocar a chave, senão o PC não vai conseguir abri-las."
    }

    /// Cifra com a chave do pareamento, guarda na fila de pedidos e dispara a sincronização.
    @MainActor
    static func guardar(_ m: Msg, em ctx: ModelContext) throws {
        guard let par = Keychain.load() else { throw Erro(errorDescription: "Leia o QR Code no PC primeiro.") }
        ctx.insert(try Pedido.novo(msg: m, chave: SymmetricKey(data: par.chave)))
        try ctx.save()
        Task { await Sync.shared.run() }
    }
}

extension Destinos {
    static let chavePendentes = "cofresPendentes"

    /// Lista local + cofres criados aqui que o PC ainda não confirmou. `restantes` = os que seguem pendentes.
    static func mesclar(locais: [Cofre], pendentes: [Cofre]) -> (lista: [Cofre], restantes: [Cofre]) {
        let nomes = Set(locais.map(\.nome))
        let restantes = pendentes.filter { !nomes.contains($0.nome) }
        return (locais + restantes, restantes)
    }

    static func pendentes(_ defaults: UserDefaults = .standard) -> [Cofre] {
        defaults.data(forKey: chavePendentes).flatMap { try? JSONDecoder().decode([Cofre].self, from: $0) } ?? []
    }

    static func guardarPendentes(_ p: [Cofre], _ defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(p), forKey: chavePendentes)
    }

    /// O que a UI mostra: cofres do PC + os criados no iPhone ainda "aguardando o PC".
    static func carregarComPendentes(defaults: UserDefaults = .standard) -> [Cofre] {
        let antes = pendentes(defaults)
        let r = mesclar(locais: carregarLocal(), pendentes: antes)
        if r.restantes.count != antes.count { guardarPendentes(r.restantes, defaults) }
        return r.lista
    }
}
