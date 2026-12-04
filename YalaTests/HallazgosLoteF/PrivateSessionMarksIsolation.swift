//
//  PrivateSessionMarksIsolation.swift
//  YalaTests
//
//  Hallazgo h-efee940f62 (lote F de 2.3.1, 2026-12-03): ~30 suites asignan `SessionState.shared.hasPrivateSession` y
//  no devuelven nada a su sitio. Asignar PERSISTE: el `didSet` escribe la marca del eje en `.standard`, con `false`
//  borra además el testigo del Apple ID, la marca de «nació de activar Yala completo» y la de «Solo grupos», y publica
//  al App Group la clave con la que el widget decide si invita a activar Yala completo. Todo eso vive en las
//  preferencias del simulador, que comparten los unit y los XCUITest del mismo bundle, así que la corrida siguiente
//  arrancaba con lo que dejó la última suite.
//
//  El `.privateSessionCellPinned` que ya existía guarda solo la marca principal y la ENCIENDE: sirve a quien necesita
//  la celda C, no a quien la apaga a mitad del test. Este trait guarda las seis claves, entra con ellas limpias y deja
//  todo como estaba, también el espejo de `SessionState.shared`.
//

import Foundation
import Testing
@testable import Yala

/// Las seis claves que escribe asignar `SessionState.shared.hasPrivateSession` (su `didSet` y `PrivateSessionMark.set`).
@MainActor
enum PrivateSessionMarksCells {
    static var all: [SharedStateCell] {
        let standard = UserDefaults.standard
        var cells = [
            SharedStateCell(standard, PrivateSessionMark.userDefaultsKey, "standard"),
            SharedStateCell(standard, PrivateSessionMark.bornFromFullActivationKey, "standard"),
            SharedStateCell(standard, PrivateSessionAppleIDWitness.userDefaultsKey, "standard"),
            SharedStateCell(standard, GroupsOnlyViewMark.userDefaultsKey, "standard"),
            SharedStateCell(standard, GroupsOnlyViewMark.sinceUserDefaultsKey, "standard"),
        ]
        // Por el mismo camino que la escribe `WidgetDataCache.publishSessionShell` (su `sharedDefaults`).
        if let appGroup = UserDefaults(suiteName: SharedContainerService.appGroupIdentifier) {
            cells.append(SharedStateCell(appGroup, WidgetDataCache.groupsOnlySessionKey, "App Group"))
        }
        return cells
    }
}

/// Turno → captura las seis claves → las limpia, re-lee el espejo y vuelve a limpiar → ejecuta → restaura, re-lee el
/// espejo y vuelve a restaurar.
///
/// **La segunda restauración no sobra**: re-leer el espejo puede cambiar `hasPrivateSession`, y su `didSet` publica la
/// clave del widget otra vez aunque no persista la marca. Sin ella, el App Group se quedaba con lo que dedujo el espejo y
/// no con lo que había. La re-lectura no escribe las marcas (`refreshPrivateSessionMirror`), así que la segunda pasada
/// solo puede tocar esa clave.
@MainActor
func withPrivateSessionMarksIsolated(perform body: () async throws -> Void) async throws {
    // Celdas vacías: solo pide el turno (o lo reusa si ya hay un scope por encima). La captura va dentro, con el turno.
    try await withSharedStateIsolated(cells: []) {
        let cells = PrivateSessionMarksCells.all
        let snapshot = SharedStateSnapshot.capture(cells)
        SharedStateSnapshot.clear(cells)
        SessionState.shared.refreshPrivateSessionMirror()
        // Re-leer el espejo vuelve a publicar la clave del widget: se limpia otra vez para entrar con las seis vacías.
        SharedStateSnapshot.clear(cells)

        @MainActor func settle() {
            snapshot.restore()
            SessionState.shared.refreshPrivateSessionMirror()
            snapshot.restore()
        }

        do {
            try await body()
        } catch {
            // Un `#expect` que falla lanza: lo de dentro no puede depender de que el test pase.
            settle()
            throw error
        }
        settle()
    }
}

/// Trait de suite: cada test corre con las marcas del eje de sesión limpias y las deja como estaban. Recursivo, como
/// `SharedStateIsolation`. Va en la `@Suite` que contiene la asignación; lo exige `PrivateSessionMarksIsolationTests`.
struct PrivateSessionMarksIsolation: SuiteTrait, TestTrait, TestScoping {
    var isRecursive: Bool { true }

    func provideScope(
        for test: Test,
        testCase: Test.Case?,
        performing function: @concurrent @Sendable () async throws -> Void
    ) async throws {
        try await withPrivateSessionMarksIsolated {
            try await function()
        }
    }
}

extension Trait where Self == PrivateSessionMarksIsolation {
    /// Guarda y restaura las seis claves que escribe asignar `SessionState.shared.hasPrivateSession`, con su espejo.
    static var privateSessionMarksIsolated: Self { Self() }
}
