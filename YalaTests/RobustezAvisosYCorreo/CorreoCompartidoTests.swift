//
//  CorreoCompartidoTests.swift
//  YalaTests
//
//  Robustez de avisos y correo (29-nov-2026), punto 6: el aviso de un correo del banco que creó OTRO teléfono se limpia
//  en este al resolver su borrador. El escenario es el del teléfono B: el push trae `mailDraftId`, el borrador llega por
//  la nube con ese id como identidad y B nunca apuntó la pareja (eso lo hacía solo el teléfono que trajo la cola).
//
//  El caso de control lo da la misma suite: sin aprender la pareja, la limpieza deja el aviso, que es el bug.
//

import Foundation
import Testing

@testable import Yala

@Suite("Robustez · el aviso del correo de otro teléfono se limpia aquí", .serialized)
@MainActor
struct CorreoCompartidoTests {

    private static let mailDraftID = "3F2C8A1E-7B4D-4E9A-9C21-5D6E7F809A1B"

    private func defaultsAislados() throws -> UserDefaults {
        let nombre = "CorreoCompartidoTests-\(UUID().uuidString)"
        return try #require(testDefaults(suiteName: nombre))
    }

    /// El aviso del correo tal como lo lee `NotificationService` de lo entregado en B.
    private func avisoDelCorreo() -> NotificacionesQueSeLimpian.Aviso {
        NotificacionesQueSeLimpian.Aviso(
            id: "push-correo-1", deepLink: "inbox/mail/\(Self.mailDraftID.lowercased())",
            correo: Self.mailDraftID, esRemoto: true, entregado: true)
    }

    /// El borrador como le llega a B por la nube: de correo, con el id del correo como identidad.
    private func borradorQueLlegoPorLaNube() -> InboxDraft {
        let draft = InboxDraft(note: "TAMBO", amount: -45.9, sourceType: .emailAlert)
        draft.syncID = UUID(uuidString: Self.mailDraftID)
        draft.createdAt = Date(timeIntervalSinceReferenceDate: 815_000_123.456)
        return draft
    }

    private func vinculos(_ defaults: UserDefaults) -> NotificacionesQueSeLimpian.Vinculos {
        let correos = (defaults.dictionary(forKey: AvisoBancoPush.Localizador.key) as? [String: Double] ?? [:])
            .mapValues { ClaveBorrador.de(Date(timeIntervalSinceReferenceDate: $0)) }
        return NotificacionesQueSeLimpian.Vinculos(correos: correos)
    }

    @Test func laIdentidadDelBorrador_esElIdDelCorreo() {
        #expect(CorreoCompartido.identidad(mailDraftID: Self.mailDraftID) == UUID(uuidString: Self.mailDraftID))
        #expect(CorreoCompartido.identidad(mailDraftID: "no-es-un-uuid") == nil)
    }

    /// Lo que se ve en B: el borrador pendiente enseña su pareja, y al resolverlo (deja de estar pendiente) el aviso se va.
    @Test func resueltoAqui_elAvisoSeVa() throws {
        let defaults = try defaultsAislados()
        let draft = borradorQueLlegoPorLaNube()
        let clave = ClaveBorrador.de(draft.createdAt)

        // Control: sin aprender la pareja, la limpieza tras resolverlo deja el aviso (el bug).
        #expect(NotificacionesQueSeLimpian.trasCambio([avisoDelCorreo()], pendientes: [], vinculos: vinculos(defaults)).isEmpty)

        // B ve el borrador pendiente: apunta la pareja.
        AvisosDeBandeja.apuntarCorreosCompartidos([draft], defaults: defaults)
        // Mientras sigue pendiente, el aviso se queda: es un recordatorio útil.
        #expect(NotificacionesQueSeLimpian.trasCambio([avisoDelCorreo()], pendientes: [clave], vinculos: vinculos(defaults)).isEmpty)
        // Aprobado, rechazado o borrado aquí: ya no está pendiente y el aviso se va.
        #expect(NotificacionesQueSeLimpian.trasCambio([avisoDelCorreo()], pendientes: [], vinculos: vinculos(defaults)) == ["push-correo-1"])
        // Y por el camino del gesto concreto (guardarlo editado, aprobarlo): también.
        #expect(NotificacionesQueSeLimpian.deBorradores([clave], en: [avisoDelCorreo()], vinculos: vinculos(defaults)) == ["push-correo-1"])
    }

    /// Lo que no es un correo, o no trae identidad, no apunta nada; y lo ya apuntado igual no se reescribe.
    @Test func soloCorreosConIdentidad_ySinReescribir() {
        let id = UUID()
        let creado = Date(timeIntervalSinceReferenceDate: 815_000_000)
        let pendientes = [
            CorreoCompartido.Pendiente(esCorreo: false, syncID: UUID(), creadoEn: creado),
            CorreoCompartido.Pendiente(esCorreo: true, syncID: nil, creadoEn: creado),
            CorreoCompartido.Pendiente(esCorreo: true, syncID: id, creadoEn: creado),
            CorreoCompartido.Pendiente(esCorreo: true, syncID: id, creadoEn: creado),
        ]
        let nuevas = CorreoCompartido.parejasPorApuntar(pendientes, apuntadas: [:])
        #expect(nuevas.map(\.mailDraftID) == [id.uuidString.lowercased()])
        let yaApuntada = [id.uuidString.lowercased(): creado.timeIntervalSinceReferenceDate]
        #expect(CorreoCompartido.parejasPorApuntar(pendientes, apuntadas: yaApuntada).isEmpty)
        // Con otro instante (la fila cambió al volver de la nube), manda la fila.
        let otra = [id.uuidString.lowercased(): creado.timeIntervalSinceReferenceDate - 1]
        #expect(CorreoCompartido.parejasPorApuntar(pendientes, apuntadas: otra).map(\.creadoEn) == [creado])
    }

    /// El borrador del correo nace con el id del correo como identidad, en el sitio que lo crea (source-scan: el
    /// servicio pide red y nube).
    @Test func elBorradorDelCorreoNaceConElIdComoIdentidad() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let lines = try String(contentsOf: root.appendingPathComponent("Yala/App/Services/BankEmailDraftService.swift"), encoding: .utf8)
            .split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.hasPrefix("//") }
        let asigna = try #require(lines.firstIndex(of: "if let identidad = CorreoCompartido.identidad(mailDraftID: dto.id) { draft.syncID = identidad }"))
        let apunta = try #require(lines.firstIndex { $0.hasPrefix("AvisoBancoPush.Localizador.apuntar(mailDraftID: dto.id,") })
        // En la misma rama del correo (no la de la web), justo antes de apuntar la pareja local.
        #expect(lines[asigna - 1] == "if !fromWeb {")
        #expect(asigna < apunta)
    }
}
