import Foundation
import Observation

/// Dados pessoais leves (último cofre, nome): arquivo em Application Support/Rumo, protegido e fora do backup.
/// O UserDefaults fica só para preferências de interface (tema, retenção).
struct Preferencias: Codable, Equatable {
    var ultimoCofre = ""
    var nome = ""

    static func arquivo(base: URL = Fila.base) -> URL {
        base.appendingPathComponent("Rumo/preferencias.json")
    }

    static func carregar(de url: URL = arquivo()) -> Preferencias {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(Preferencias.self, from: $0) } ?? Preferencias()
    }

    func salvar(em url: URL = Preferencias.arquivo()) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        Destinos.excluirDoBackup(url)
    }

    /// Versões antigas guardavam isto no UserDefaults: move para o arquivo (uma vez). `nil` se não havia nada.
    static func migrarDoUserDefaults(_ d: UserDefaults = .standard) -> Preferencias? {
        let cofre = d.string(forKey: "rumo.ultimoCofre"), nome = d.string(forKey: "nomeUsuario")
        guard cofre != nil || nome != nil else { return nil }
        d.removeObject(forKey: "rumo.ultimoCofre")
        d.removeObject(forKey: "nomeUsuario")
        return Preferencias(ultimoCofre: cofre ?? "", nome: nome ?? "")
    }
}

/// Estado observável das preferências pessoais, para a UI.
@MainActor
@Observable
final class Prefs {
    static let shared = Prefs()
    private(set) var ultimoCofre: String
    private(set) var nome: String
    @ObservationIgnored private let url: URL

    init(url: URL = Preferencias.arquivo(), defaults: UserDefaults = .standard) {
        self.url = url
        var p = Preferencias.carregar(de: url)
        if let antigo = Preferencias.migrarDoUserDefaults(defaults) {
            if p.ultimoCofre.isEmpty { p.ultimoCofre = antigo.ultimoCofre }
            if p.nome.isEmpty { p.nome = antigo.nome }
            try? p.salvar(em: url)
        }
        ultimoCofre = p.ultimoCofre
        nome = p.nome
    }

    func definirUltimoCofre(_ valor: String) { ultimoCofre = valor; gravar() }
    func definirNome(_ valor: String) { nome = valor; gravar() }

    private func gravar() { try? Preferencias(ultimoCofre: ultimoCofre, nome: nome).salvar(em: url) }
}

/// O que a raiz pode mostrar por trás da trava e da capa de privacidade.
enum ConteudoVisivel {
    /// Trancado: nem desenha o conteúdo (a tela de bloqueio não pode deixar nada no VoiceOver).
    static func renderizar(bloqueado: Bool) -> Bool { !bloqueado }
    /// Sob a capa ou a trava, o conteúdo sai da árvore de acessibilidade.
    static func acessivel(bloqueado: Bool, cobrir: Bool) -> Bool { !bloqueado && !cobrir }
}
