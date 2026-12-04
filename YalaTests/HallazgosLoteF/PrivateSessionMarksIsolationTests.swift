//
//  PrivateSessionMarksIsolationTests.swift
//  YalaTests
//
//  Hallazgo h-efee940f62 (lote F de 2.3.1): el ayudante deja las seis claves y el espejo como estaban, y TODA asignación
//  de `SessionState.shared.hasPrivateSession` en una prueba vive en una suite que aísla la marca. El escáner fija el
//  criterio, no la lista de hoy: una suite nueva que asigne sin el trait lo pone rojo.
//

import Foundation
import Testing
@testable import Yala

@Suite("Lote F · las pruebas que asignan la sesión privada dejan el simulador como estaba",
       .serialized, .privateSessionMarksIsolated)
@MainActor
struct PrivateSessionMarksIsolationTests {

    private struct Boom: Error {}

    /// Un valor distinto en cada celda, para ver que vuelve EL MISMO y no uno cualquiera.
    private func seedSentinels() -> [String: Any] {
        var seeded: [String: Any] = [:]
        for (index, cell) in PrivateSessionMarksCells.all.enumerated() {
            let value: Any
            switch cell.key {
            case PrivateSessionMark.userDefaultsKey, PrivateSessionMark.bornFromFullActivationKey,
                 GroupsOnlyViewMark.userDefaultsKey, WidgetDataCache.groupsOnlySessionKey:
                value = true
            default:
                value = "centinela-\(index)"
            }
            cell.store.set(value, forKey: cell.key)
            seeded[cell.storeLabel + "/" + cell.key] = value
        }
        return seeded
    }

    private func expectCells(equal seeded: [String: Any], sourceLocation: SourceLocation = #_sourceLocation) {
        for cell in PrivateSessionMarksCells.all {
            let now = cell.store.object(forKey: cell.key)
            let expected = seeded[cell.storeLabel + "/" + cell.key]
            // Por `NSObject`: `UserDefaults` devuelve un `Bool` como `NSNumber`, y comparado como texto no casaría.
            #expect((now as? NSObject) == (expected as? NSObject),
                    "\(cell.storeLabel) · \(cell.key) no volvió a como estaba.", sourceLocation: sourceLocation)
        }
    }

    @Test("Las seis celdas existen: cinco en .standard y la del widget en el App Group")
    func cellsCoverEverythingTheDidSetWrites() {
        let cells = PrivateSessionMarksCells.all
        #expect(cells.count == 6)
        #expect(cells.contains { $0.key == WidgetDataCache.groupsOnlySessionKey && $0.storeLabel == "App Group" })
    }

    @Test("Apagar y encender la sesión dentro del scope: al salir, las seis claves y el espejo como antes")
    func assignmentsInsideTheScope_leaveNothingBehind() async throws {
        let seeded = seedSentinels()
        SessionState.shared.refreshPrivateSessionMirror()
        #expect(SessionState.shared.hasPrivateSession, "Control: la marca sembrada enciende el espejo.")

        try await withPrivateSessionMarksIsolated {
            // Entra limpio: ninguna celda escrita, y el espejo lee la ausencia (`hasPrivateSession` ⇒ `true`).
            for cell in PrivateSessionMarksCells.all {
                #expect(cell.store.object(forKey: cell.key) == nil, "\(cell.key) no entró limpia.")
            }
            #expect(PrivateSessionMark.raw() == nil)
            // Lo que hacen las ~30 suites: apagar (borra testigo, nacimiento y «Solo grupos») y volver a encender.
            SessionState.shared.hasPrivateSession = false
            #expect(PrivateSessionMark.raw() == false, "Control: asignar persiste.")
            SessionState.shared.hasPrivateSession = true
            SessionState.shared.hasPrivateSession = false
        }

        expectCells(equal: seeded)
        #expect(SessionState.shared.hasPrivateSession == PrivateSessionMark.hasPrivateSession(),
                "El espejo se quedó con lo de dentro.")
    }

    @Test("Con el cuerpo en rojo también restaura")
    func failingBody_stillRestores() async throws {
        let seeded = seedSentinels()
        SessionState.shared.refreshPrivateSessionMirror()

        await #expect(throws: Boom.self) {
            try await withPrivateSessionMarksIsolated {
                SessionState.shared.hasPrivateSession = false
                throw Boom()
            }
        }

        expectCells(equal: seeded)
        #expect(SessionState.shared.hasPrivateSession == PrivateSessionMark.hasPrivateSession())
    }

    @Test("Una ausencia vuelve como ausencia, no como «false» escrito")
    func absentCells_comeBackAbsent() async throws {
        SharedStateSnapshot.clear(PrivateSessionMarksCells.all)
        SessionState.shared.refreshPrivateSessionMirror()

        try await withPrivateSessionMarksIsolated {
            SessionState.shared.hasPrivateSession = false
        }

        for cell in PrivateSessionMarksCells.all {
            #expect(cell.store.object(forKey: cell.key) == nil, "\(cell.storeLabel) · \(cell.key) quedó escrita.")
        }
    }

    // MARK: - El criterio

    /// Las asignaciones en tiempo de ejecución (no las de un literal ni las de un comentario) y la `@Suite` que las
    /// contiene. Una asignación fuera de toda `@Suite` cuenta como sin aislar.
    struct Finding: Equatable {
        let file: String
        let line: Int
        let isolated: Bool
    }

    static let assignment = /^\s*(defer\s*\{\s*)?SessionState\.shared\.hasPrivateSession\s*=[^=]/
    static let isolatingTraits = [".privateSessionMarksIsolated", ".privateSessionCellPinned"]

    static func findings(in source: String, file: String) -> [Finding] {
        let lines = source.components(separatedBy: "\n")
        var insideMultilineString = false
        var suiteHeaderStart: Int?
        var suiteHeader = ""
        var currentSuiteIsolated = false
        var collectingHeader = false
        var result: [Finding] = []

        for (index, raw) in lines.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            // Un literal de varias líneas (los escaneos de cableado citan código): lo de dentro no se ejecuta.
            let tripleQuotes = raw.components(separatedBy: "\"\"\"").count - 1
            if insideMultilineString {
                if tripleQuotes % 2 == 1 { insideMultilineString = false }
                continue
            }
            if tripleQuotes % 2 == 1 { insideMultilineString = true; continue }
            if trimmed.hasPrefix("//") { continue }

            if trimmed.hasPrefix("@Suite") {
                suiteHeaderStart = index
                suiteHeader = ""
                collectingHeader = true
            }
            if collectingHeader {
                suiteHeader += " " + trimmed
                // La cabecera acaba en la declaración del tipo.
                if trimmed.contains("struct ") || trimmed.contains("class ") || trimmed.contains("extension ") {
                    collectingHeader = false
                    currentSuiteIsolated = isolatingTraits.contains { suiteHeader.contains($0) }
                }
                continue
            }
            if raw.firstMatch(of: assignment) != nil {
                result.append(Finding(file: file, line: index + 1,
                                      isolated: suiteHeaderStart != nil && currentSuiteIsolated))
            }
        }
        return result
    }

    private static var testsRoot: URL {
        // …/YalaTests/HallazgosLoteF/este fichero → …/YalaTests
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    @Test("Toda asignación de la sesión privada en una prueba vive en una suite que aísla la marca")
    func everyAssignment_livesInAnIsolatedSuite() throws {
        let root = Self.testsRoot
        let enumerator = try #require(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
        var all: [Finding] = []
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let source = try String(contentsOf: url, encoding: .utf8)
            all += Self.findings(in: source, file: url.path.replacingOccurrences(of: root.path + "/", with: ""))
        }
        // Control: el escáner ve las asignaciones que había al escribirlo (28 suites, más de 60 asignaciones).
        #expect(all.count >= 60, "El escáner solo vio \(all.count) asignaciones: no está leyendo el árbol.")
        let loose = all.filter { !$0.isolated }
        #expect(loose.isEmpty, """
            Estas asignaciones escriben la marca del eje en el simulador sin devolverla. Pon \
            `.privateSessionMarksIsolated` en su @Suite:
            \(loose.map { "\($0.file):\($0.line)" }.joined(separator: "\n"))
            """)
    }

    @Test("El escáner caza una suite sin trait, y no cuenta comentarios ni literales")
    func scanner_hasTeeth() {
        let bad = """
        @Suite("x", .serialized)
        struct X {
            func a() {
                SessionState.shared.hasPrivateSession = false
            }
        }
        """
        #expect(Self.findings(in: bad, file: "bad") == [Finding(file: "bad", line: 4, isolated: false)])

        let good = """
        @Suite("y", .serialized,
               .privateSessionMarksIsolated)
        struct Y {
            func a() {
                defer { SessionState.shared.hasPrivateSession = true }
                // SessionState.shared.hasPrivateSession = false
            }
        }
        """
        #expect(Self.findings(in: good, file: "good") == [Finding(file: "good", line: 5, isolated: true)])

        let quote = "\"\"\""
        let literal = "let s = \(quote)\n    SessionState.shared.hasPrivateSession = false\n\(quote)\n"
        #expect(Self.findings(in: literal, file: "lit").isEmpty)

        let comparison = "@Suite(\"z\")\nstruct Z {\n    SessionState.shared.hasPrivateSession == false\n}"
        #expect(Self.findings(in: comparison, file: "cmp").isEmpty)
    }
}
