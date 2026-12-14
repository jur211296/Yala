//
//  InvitacionCaducadaAvisaTests.swift
//  YalaTests
//
//  Lote L24b · YAL-65 (`groups-join-intent-expires-silently-after-transient-failures`).
//
//  Una invitación que la persona confirmó («Unirme al grupo») y que no llegó a completarse por fallos pasajeros
//  caducaba a los 7 días sin que nadie se lo dijera: `PendingJoinStore.all(now:)` la purgaba y solo contaba el canario.
//  Desde este lote la purga lo avisa con el banner que ya existe en la pestaña Grupos (`groups.invite.expired.banner`),
//  que pinta el tracker en `.failed(.expired)`. El reloj va inyectado: nada de `.now` en la lógica probada.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("L24b · YAL-65 · la invitación que caduca lo avisa", .serialized)
struct InvitacionCaducadaAvisaTests {

    private let ahora = Date(timeIntervalSince1970: 1_765_600_000)

    private func aislar() throws -> () -> Void {
        let suite = "test.l24b.caduca.\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: suite))
        PendingJoinStore.defaults = defaults
        GroupJoinIntentTracker.shared.clear()
        return {
            PendingJoinStore.defaults = .standard
            defaults.removePersistentDomain(forName: suite)
            GroupJoinIntentTracker.shared.clear()
        }
    }

    private func invitacion(grupo: String, creada: Date, confirmada: Bool) -> PendingJoinEntry {
        PendingJoinEntry(
            zoneName: grupo, zoneOwnerName: "",
            createdAt: creada,
            backendGroupID: grupo, inviteToken: "tok",
            inviteConfirmedAt: confirmada ? creada : nil)
    }

    /// La que la persona confirmó y caduca sin completarse: el banner de la pestaña Grupos sale para ESA invitación.
    @Test func confirmadaQueCaduca_avisa() throws {
        let limpiar = try aislar(); defer { limpiar() }
        let grupo = "SplitGroup-\(UUID().uuidString)"
        PendingJoinStore.save(invitacion(
            grupo: grupo, creada: ahora.addingTimeInterval(-PendingJoinStore.ttl - 60), confirmada: true))

        #expect(PendingJoinStore.all(now: ahora).isEmpty)

        #expect(GroupJoinIntentTracker.shared.phase == .failed(.expired),
                "La invitación caducó sin aviso: el tracker quedó en \(GroupJoinIntentTracker.shared.phase).")
        #expect(GroupJoinIntentTracker.shared.zoneName == grupo)
    }

    /// Un segundo antes del TTL sigue viva y no avisa nada.
    @Test func vigente_noAvisa() throws {
        let limpiar = try aislar(); defer { limpiar() }
        let grupo = "SplitGroup-\(UUID().uuidString)"
        PendingJoinStore.save(invitacion(
            grupo: grupo, creada: ahora.addingTimeInterval(-PendingJoinStore.ttl + 1), confirmada: true))

        #expect(PendingJoinStore.all(now: ahora).count == 1)
        #expect(GroupJoinIntentTracker.shared.phase == .idle)
    }

    /// Una invitación que nadie confirmó (la hoja no se llegó a aceptar) caduca en silencio, como antes: no hubo unión
    /// que fallara y el banner diría algo falso («no pudimos conectar»).
    @Test func sinConfirmar_caducaEnSilencio() throws {
        let limpiar = try aislar(); defer { limpiar() }
        let grupo = "SplitGroup-\(UUID().uuidString)"
        PendingJoinStore.save(invitacion(
            grupo: grupo, creada: ahora.addingTimeInterval(-PendingJoinStore.ttl - 60), confirmada: false))

        #expect(PendingJoinStore.all(now: ahora).isEmpty)
        #expect(GroupJoinIntentTracker.shared.phase == .idle)
    }

    /// El aviso sale UNA vez: la purga ya se llevó la invitación, así que la siguiente lectura no vuelve a avisar
    /// aunque la persona haya cerrado el banner.
    @Test func avisaUnaSolaVez() throws {
        let limpiar = try aislar(); defer { limpiar() }
        let grupo = "SplitGroup-\(UUID().uuidString)"
        PendingJoinStore.save(invitacion(
            grupo: grupo, creada: ahora.addingTimeInterval(-PendingJoinStore.ttl - 60), confirmada: true))

        _ = PendingJoinStore.all(now: ahora)
        GroupJoinIntentTracker.shared.clear()  // la persona cerró el banner
        _ = PendingJoinStore.all(now: ahora)
        #expect(GroupJoinIntentTracker.shared.phase == .idle)
    }
}
