//
//  RemovedSelfCleanupTests.swift
//  YalaTests / LoteNocturno20261220
//
//  YAL-119 · Si te expulsan de un grupo y vuelves antes del siguiente arranque, hay dos filas tuyas en la zona: la
//  expulsada y la del re-join. El limpiado de «me expulsaron» borra el grupo con sus gastos, así que corre SOLO si
//  ninguna fila tuya de la zona está activa (decisión de Jürgen del 2026-09-06: manda la fila activa, no se borra nada).
//  Se fija en las dos direcciones de las dos filas y en el caso en que sí corre.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote nocturno 20-dic · YAL-119 · expulsión y reingreso a un grupo", .serialized)
@MainActor
struct RemovedSelfCleanupTests {

    private let viejo = Date(timeIntervalSince1970: 1_700_000_000)
    private let nuevo = Date(timeIntervalSince1970: 1_700_500_000)

    private func fila(_ zone: String, _ nombre: String, _ status: SplitMemberStatus, mia: Bool, joinedAt: Date,
                      memberKey: String? = nil) -> SplitMember {
        let member = SplitMember(groupZoneID: zone, displayName: nombre, status: status, isCurrentUser: mia)
        member.joinedAt = joinedAt
        member.memberKey = memberKey
        return member
    }

    @Test("(a) canónica activa + gemela expulsada ⇒ no se borra nada")
    func canonicalActive_twinRemoved_doesNotClean() throws {
        let context = try makeTestContext()
        context.insert(fila("zona-a", "Yo", .active, mia: true, joinedAt: viejo))
        context.insert(fila("zona-a", "Yo", .removed, mia: true, joinedAt: nuevo))
        context.insert(fila("zona-a", "Ana", .active, mia: false, joinedAt: viejo))
        try context.save()

        #expect(try AppBootstrapper.removedSelfCleanupZones(context: context).isEmpty)
    }

    @Test("(b) canónica expulsada + gemela activa (el re-join) ⇒ no se borra nada")
    func canonicalRemoved_twinActive_doesNotClean() throws {
        let context = try makeTestContext()
        context.insert(fila("zona-b", "Yo", .removed, mia: true, joinedAt: viejo))
        context.insert(fila("zona-b", "Yo", .active, mia: true, joinedAt: nuevo))
        try context.save()

        #expect(try AppBootstrapper.removedSelfCleanupZones(context: context).isEmpty)
    }

    @Test("(c) todas mis filas expulsadas ⇒ corre el limpiado, solo en esa zona")
    func allMyRowsRemoved_cleansThatZone() throws {
        let context = try makeTestContext()
        context.insert(fila("zona-c", "Yo", .removed, mia: true, joinedAt: viejo))
        context.insert(fila("zona-c", "Yo", .removed, mia: true, joinedAt: nuevo))
        context.insert(fila("zona-c", "Ana", .active, mia: false, joinedAt: viejo))
        // Una zona donde la expulsada es otra persona y yo sigo dentro: no se toca.
        context.insert(fila("zona-otra", "Yo", .active, mia: true, joinedAt: viejo))
        context.insert(fila("zona-otra", "Beto", .removed, mia: false, joinedAt: viejo))
        // Una zona donde no soy miembro: tampoco.
        context.insert(fila("zona-ajena", "Caro", .removed, mia: false, joinedAt: viejo))
        try context.save()

        #expect(try AppBootstrapper.removedSelfCleanupZones(context: context) == ["zona-c"])
    }

    /// La gemela del re-join baja del canal backend con el flag `isCurrentUser` APAGADO (el pull no lo escribe): solo la
    /// reconoce la resolución plural (por `sub`). Con el flag a secas —el guard de antes— el limpiado borraba el grupo.
    @Test("MUTACIÓN: la gemela activa con el flag apagado la reconoce la resolución plural, no el flag")
    func activeTwinWithoutTheFlag_isRecognisedByThePluralResolution() throws {
        let context = try makeTestContext()
        context.insert(fila("zona-d", "Yo", .removed, mia: true, joinedAt: viejo))
        context.insert(fila("zona-d", "Yo", .active, mia: false, joinedAt: nuevo, memberKey: "sub-yo"))
        try context.save()

        let plural: @MainActor @Sendable ([SplitMember]) -> [SplitMember] = { $0.filter { $0.isCurrentUser || $0.memberKey == "sub-yo" } }
        #expect(try AppBootstrapper.removedSelfCleanupZones(context: context, resolveMine: plural).isEmpty)

        // Control: con solo el flag (lo que miraba el guard viejo) la zona saldría a limpiar.
        let soloFlag: @MainActor @Sendable ([SplitMember]) -> [SplitMember] = { $0.filter(\.isCurrentUser) }
        #expect(try AppBootstrapper.removedSelfCleanupZones(context: context, resolveMine: soloFlag) == ["zona-d"])
    }

    @Test("la decisión: solo con alguna fila mía expulsada y ninguna activa")
    func decisionTable() {
        let activa = fila("z", "Yo", .active, mia: true, joinedAt: viejo)
        let expulsada = fila("z", "Yo", .removed, mia: true, joinedAt: viejo)
        let pendiente = fila("z", "Yo", .pendingApproval, mia: true, joinedAt: nuevo)
        #expect(!RemovedSelfCleanupDecision.cleansUp(myRows: []))
        #expect(!RemovedSelfCleanupDecision.cleansUp(myRows: [activa]))
        #expect(!RemovedSelfCleanupDecision.cleansUp(myRows: [activa, expulsada]))
        #expect(!RemovedSelfCleanupDecision.cleansUp(myRows: [expulsada, activa]))
        #expect(RemovedSelfCleanupDecision.cleansUp(myRows: [expulsada]))
        #expect(RemovedSelfCleanupDecision.cleansUp(myRows: [expulsada, pendiente]),
                "una solicitud pendiente no es una fila activa: la decisión habla solo de `active`")
    }
}
