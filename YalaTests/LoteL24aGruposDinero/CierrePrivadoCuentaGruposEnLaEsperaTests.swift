//
//  CierrePrivadoCuentaGruposEnLaEsperaTests.swift
//  YalaTests · lote L24a (card z4fw)
//
//  Cierre de la sesión privada (celda C): lo que se apuntaba en un grupo durante la última espera de iCloud
//  (`armAfterCredentials`, con la sesión ya suelta) solo vivía en el History de Grupos, y el recuento pegado al arm no lo
//  leía: el borrado se lo llevaba sin aviso (ticket `private-sign-out-misses-group-edits-made-during-the-icloud-wait`).
//  Ahora, tras una captura TERMINADA en ese mismo gesto, el recuento lee el History sin escribir y lo cuenta.
//
//  El recorrido entero (la espera de iCloud con una edición dentro) no cabe en un unit test: lo cubren la tabla de la
//  decisión y el cableado, y el paso de device-QA del ticket.
//

import Foundation
import Testing

@testable import Yala

@Suite("Lote L24a · z4fw · el cierre privado cuenta lo apuntado en grupos durante la espera de iCloud")
struct CierrePrivadoCuentaGruposEnLaEsperaTests {

    // MARK: - La decisión

    @Test("Tabla: quién lee el History de Grupos al contar la pérdida")
    func tablaDeLectura() {
        typealias S = CloudSessionSignOut
        // Antes del lote: solo la captura atascada y lo aceptado sobre ella.
        #expect(S.groupsLossReadsHistory(captureStuck: true, capturedForThisExit: false, acceptedReadsUncaptured: false))
        #expect(S.groupsLossReadsHistory(captureStuck: false, capturedForThisExit: false, acceptedReadsUncaptured: true))
        // El caso de la card: la captura de este gesto terminó; lo apuntado después solo está en el History.
        #expect(S.groupsLossReadsHistory(captureStuck: false, capturedForThisExit: true, acceptedReadsUncaptured: false))
        // Control: sin ninguna, no se lee (sin cursor anclado la sonda leería el History entero).
        #expect(!S.groupsLossReadsHistory(captureStuck: false, capturedForThisExit: false, acceptedReadsUncaptured: false))
    }

    // MARK: - El cableado

    private static func source() throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Yala/Services/CloudSync/CloudSessionSignOut.swift"),
                          encoding: .utf8)
    }

    /// Cuerpo de la función que empieza en `signature`, hasta su llave de cierre.
    private static func body(of signature: String, in code: String) throws -> String {
        let start = try #require(code.range(of: signature))
        var depth = 0
        var index = start.lowerBound
        var opened = false
        while index < code.endIndex {
            let ch = code[index]
            if ch == "{" { depth += 1; opened = true }
            if ch == "}" { depth -= 1; if opened && depth == 0 { break } }
            index = code.index(after: index)
        }
        return String(code[start.lowerBound..<index])
    }

    @Test("MUTACIÓN: la captura terminada enciende la lectura, y solo ella")
    func laCapturaTerminadaEnciendeLaLectura() throws {
        let code = try Self.source()
        let capture = try Self.body(
            of: "private func captureGroupsBeforeCountingThem(context: ModelContext, kind: CloudSignOutFlowLogic.ExitKind) async -> Bool {",
            in: code)
        #expect(capture.contains("if capture == .completed { groupsCapturedForThisExit = true }"),
                "sin esto el recuento del arm no lee el History y lo apuntado en la espera se borra sin aviso")
        // Una sola escritura a `true` en todo el fichero: una en otro sitio leería el History sin cursor anclado.
        #expect(code.components(separatedBy: "groupsCapturedForThisExit = true").count == 2)
    }

    @Test("MUTACIÓN: cada gesto nuevo la baja, junto a la del atasco")
    func cadaGestoLaBaja() throws {
        let code = try Self.source()
        let resets = code.components(separatedBy: "groupsCaptureStuck = false\n        groupsCapturedForThisExit = false").count - 1
        #expect(resets == 2, "un gesto que no la baja hereda la lectura de otro y lee el History sin cursor anclado")
    }

    @Test("MUTACIÓN: el recuento de la pérdida decide con la tabla y le pasa el flag")
    func elRecuentoDecideConLaTabla() throws {
        let code = try Self.source()
        let uncaptured = try Self.body(
            of: "private func groupsLossUncaptured(context: ModelContext) -> Set<String>? {", in: code)
        #expect(uncaptured.contains("capturedForThisExit: groupsCapturedForThisExit"))
        #expect(uncaptured.contains("guard Self.groupsLossReadsHistory("))
        // Y el arm sigue contando grupos con `blockIfGroupsCannotUpload`, después del último `await`.
        let arm = try Self.body(
            of: "private func armAfterCredentials(context: ModelContext, kind: CloudSignOutFlowLogic.ExitKind, export: ExportPolicy) async {",
            in: code)
        let check = try #require(arm.range(
            of: "if blockIfGroupsCannotUpload(context: context, kind: kind, lossExit: .finalize(kind: kind, export: export)) { return }"))
        let armWipe = try #require(arm.range(of: "StorageModePersistence.armSignOutWipe()"))
        let tramo = arm[check.upperBound..<armWipe.lowerBound]
            .split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        #expect(!tramo.contains("await "), "un `await` entre el recuento y el arm deja entrar un cambio sin contar")
    }
}
