import XCTest
@testable import Rumo

final class ConteudoVisivelTests: XCTestCase {
    func testContentNotRenderedWhileLocked() {
        XCTAssertFalse(ConteudoVisivel.renderizar(bloqueado: true))
        XCTAssertTrue(ConteudoVisivel.renderizar(bloqueado: false))
    }

    func testAccessibleOnlyWhenUnlockedAndUncovered() {
        XCTAssertTrue(ConteudoVisivel.acessivel(bloqueado: false, cobrir: false))
        XCTAssertFalse(ConteudoVisivel.acessivel(bloqueado: false, cobrir: true))
        XCTAssertFalse(ConteudoVisivel.acessivel(bloqueado: true, cobrir: false))
        XCTAssertFalse(ConteudoVisivel.acessivel(bloqueado: true, cobrir: true))
    }
}

final class PreferenciasTests: XCTestCase {
    private func pasta() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("pref-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    func testRoundTripAndExcludedFromBackup() throws {
        let url = Preferencias.arquivo(base: try pasta())
        let p = Preferencias(ultimoCofre: "Cofre A", nome: "Ana")
        try p.salvar(em: url)
        XCTAssertEqual(Preferencias.carregar(de: url), p)
        XCTAssertEqual(try url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
    }

    func testMissingFileGivesEmpty() throws {
        XCTAssertEqual(Preferencias.carregar(de: Preferencias.arquivo(base: try pasta())), Preferencias())
    }

    func testMigratesOldUserDefaultsOnce() {
        let d = UserDefaults(suiteName: "rumo.pref.\(UUID().uuidString)")!
        d.set("Cofre U", forKey: "rumo.ultimoCofre")
        d.set("Ana", forKey: "nomeUsuario")
        XCTAssertEqual(Preferencias.migrarDoUserDefaults(d), Preferencias(ultimoCofre: "Cofre U", nome: "Ana"))
        XCTAssertNil(d.string(forKey: "rumo.ultimoCofre"))
        XCTAssertNil(d.string(forKey: "nomeUsuario"))
        XCTAssertNil(Preferencias.migrarDoUserDefaults(d))
    }
}
