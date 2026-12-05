//
//  UITestResetRetiraElBorradoArmadoTests.swift
//  YalaTests
//
//  Card 8v73 (lote nocturno B de 2.3.1, 5-dic-2026): una prueba que llega al arm del cierre de sesión dejaba
//  `cloudSync.signOutWipeArmed` en los ajustes del simulador, el ejecutor no corre bajo `-uitest` y nadie lo desarmaba;
//  desde ahí Apple Pay, Siri y el aviso del banco no llegaban a la Bandeja en ninguna prueba posterior. Ahora lo retira
//  `-uitest-reset`. La función solo actúa con `-uitest` y `-uitest-reset` (argumentos del proceso), así que aquí se fija
//  el cableado leyendo el código, y la conducta la mide el XCUITest en orden (prueba que arma → prueba que drena).
//

import Foundation
import Testing

@Suite("Lote nocturno B · -uitest-reset retira el borrado armado del cierre de sesión")
struct UITestResetRetiraElBorradoArmadoTests {

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    /// El código sin comentarios, con los espacios colapsados: así un comentario que nombre la llamada no la cuenta.
    private func code(_ path: String) throws -> String {
        let text = try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
        return text.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.hasPrefix("//") }
            .joined(separator: " ")
    }

    @Test("El bloque de -uitest-reset llama a la retirada, una vez")
    func resetBlockCallsTheRetirement() throws {
        let boot = try code("Yala/App/AppBootstrapper.swift")
        let start = try #require(boot.range(of: "if UITestHooks.shouldReset {"))
        let call = try #require(boot.range(of: "UITestHooks.retireSignOutWipeArmForReset()"))
        #expect(call.lowerBound > start.lowerBound, "La retirada está fuera del bloque de reset.")
        #expect(boot.components(separatedBy: "UITestHooks.retireSignOutWipeArmForReset()").count - 1 == 1)
    }

    @Test("La retirada exige modo de pruebas y reset, y quita la marca de grupos antes que el arm")
    func retirementIsGatedAndOrdered() throws {
        let hooks = try code("Yala/App/UITestHooks.swift")
        let body = try #require(hooks.range(of: "static func retireSignOutWipeArmForReset() {"))
        let rest = String(hooks[body.upperBound...])
        // Hasta la función siguiente: el cuerpo lleva llaves propias (`else { return }`).
        let end = try #require(rest.range(of: "static func"))
        let inside = String(rest[..<end.lowerBound])
        #expect(inside.contains("guard isActive, shouldReset else { return }"))
        let groups = try #require(inside.range(of: "StorageModePersistence.clearSignOutWipeIncludesGroups()"))
        let arm = try #require(inside.range(of: "StorageModePersistence.clearSignOutWipeArm()"))
        #expect(groups.lowerBound < arm.lowerBound, "El arm tiene que retirarse el último, como en el arranque real.")
    }
}
