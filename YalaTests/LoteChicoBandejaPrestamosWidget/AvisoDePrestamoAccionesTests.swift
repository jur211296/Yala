//
//  AvisoDePrestamoAccionesTests.swift
//  YalaTests
//
//  Card YAL-127: el recordatorio de un préstamo en Bandeja › Avisos trae «Mandarle recordatorio» y «Mover fecha» mientras
//  te lo deban, y mover la fecha retira el aviso de hoy y programa el nuevo.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote chico · acciones del aviso de un préstamo", .serialized)
@MainActor
struct AvisoDePrestamoAccionesTests {

    private struct Mundo {
        let context: ModelContext
        let grupo: SplitGroup
        let yo: SplitMember
        let diego: SplitMember

        func pago(mio: Bool, _ monto: Double, prestamo: Bool, fecha: Date? = nil, recordar: Bool = false) throws -> SplitSettlement {
            let pago = SplitSettlement(
                groupZoneID: grupo.cloudKitZoneID, fromMemberID: (mio ? yo : diego).id.uuidString,
                toMemberID: (mio ? diego : yo).id.uuidString, amount: monto, currencyCode: "PEN", date: .now)
            pago.isConfirmed = true
            pago.isLoan = prestamo
            pago.loanDueDate = fecha
            pago.loanRemindMe = recordar
            context.insert(pago)
            try context.save()
            return pago
        }
    }

    private func mundo() throws -> Mundo {
        let context = try makeTestContext()
        let grupo = SplitGroup(name: "PRUEBA-Diego", currencyCode: "PEN")
        grupo.isPerson = true
        context.insert(grupo)
        let yo = SplitMember(groupZoneID: grupo.cloudKitZoneID, displayName: "PRUEBA-Yo", isCurrentUser: true)
        let diego = SplitMember(groupZoneID: grupo.cloudKitZoneID, displayName: "PRUEBA-Diego")
        for miembro in [yo, diego] {
            context.insert(miembro)
        }
        try context.save()
        GroupExpenseService.shared.setContext(context)
        GroupService.shared.setContext(context)
        return Mundo(context: context, grupo: grupo, yo: yo, diego: diego)
    }

    private func soltar() {
        GroupExpenseService.shared._testResetContext()
        GroupService.shared._testResetContext()
        GroupSettlementReminderService.shared.prestamosOverride = nil
    }

    private func aviso(_ id: String, tipo: TipoAviso24 = .prestamoPersona) -> AvisoGuardado24 {
        AvisoGuardado24(id: id, tipoRaw: tipo.rawValue, titulo: "PRUEBA", cuerpo: "", destino: nil, fecha: .now, leido: false)
    }

    private func aviso(de pago: SplitSettlement) -> AvisoGuardado24 {
        aviso(GroupSettlementReminderService.idPrestamo(pago.id))
    }

    @Test("Con el préstamo por cobrar salen las dos acciones, con la persona y lo que falta")
    func porCobrar() throws {
        let m = try mundo()
        defer { soltar() }
        let prestamo = try m.pago(mio: true, 500, prestamo: true, fecha: .now, recordar: true)
        _ = try m.pago(mio: false, 150, prestamo: false)
        let abierto = try #require(Avisos24Prestamo.abierto(de: aviso(de: prestamo), context: m.context))
        #expect(abierto.acciones == [.recordar, .moverFecha])
        #expect(abierto.ficha.persona == "PRUEBA-Diego")
        #expect(abierto.ficha.miNombre == "PRUEBA-Yo")
        #expect(abierto.prestamo.pendienteCentimos == 35_000)
    }

    @Test("Saldado, borrado, prestado a ti o de otro aviso: sin acciones")
    func sinAcciones() throws {
        let m = try mundo()
        defer { soltar() }
        let saldado = try m.pago(mio: true, 500, prestamo: true, fecha: .now, recordar: true)
        _ = try m.pago(mio: false, 500, prestamo: false)
        #expect(Avisos24Prestamo.abierto(de: aviso(de: saldado), context: m.context) == nil)

        let borrado = try m.pago(mio: true, 80, prestamo: true, fecha: .now, recordar: true)
        let avisoBorrado = aviso(de: borrado)
        #expect(Avisos24Prestamo.abierto(de: avisoBorrado, context: m.context) != nil, "control: antes de borrarlo, sí")
        m.context.delete(borrado)
        try m.context.save()
        #expect(Avisos24Prestamo.abierto(de: avisoBorrado, context: m.context) == nil)

        let meLoDieron = try m.pago(mio: false, 200, prestamo: true, fecha: .now)
        #expect(Avisos24Prestamo.abierto(de: aviso(de: meLoDieron), context: m.context) == nil)
    }

    @Test("Solo el recordatorio de un préstamo, por su id")
    func soloElSuyo() {
        let id = UUID()
        let clave = GroupSettlementReminderService.idPrestamo(id)
        #expect(Avisos24Prestamo.id(de: aviso(clave)) == id)
        #expect(Avisos24Prestamo.id(de: aviso(clave, tipo: .grupoActividad)) == nil)
        #expect(Avisos24Prestamo.id(de: aviso("prueba-prestamoPersona")) == nil)
        #expect(Avisos24Prestamo.id(de: aviso("prestamo-otra-cosa")) == nil)
    }

    @Test("Mover la fecha la guarda, programa el aviso nuevo y retira el de hoy; dejarla igual lo conserva")
    func moverFecha() throws {
        let m = try mundo()
        defer { soltar() }
        let calendario = Calendar.current
        let ayer = try #require(calendario.date(byAdding: .day, value: -1, to: .now))
        let enDiez = try #require(calendario.date(byAdding: .day, value: 10, to: .now))
        let prestamo = try m.pago(mio: true, 500, prestamo: true, fecha: ayer, recordar: true)
        let abierto = try #require(Avisos24Prestamo.abierto(de: aviso(de: prestamo), context: m.context))
        #expect(!Avisos24Prestamo.yaNoToca(abierto.prestamo), "con la fecha de ayer el aviso sigue tocando")

        try GroupExpenseService.shared.updateLoanDueDate(prestamo, dueDate: enDiez, remindMe: true)
        abierto.ficha.viewModel.loadData()
        let movido = try #require(abierto.ficha.prestamos.first { $0.id == prestamo.id })
        #expect(Avisos24Prestamo.yaNoToca(movido))
        #expect(Avisos24Prestamo.yaNoToca(nil), "borrado mientras tanto")

        var programados: [GroupSettlementReminderService.ProgramacionPrestamo] = []
        GroupSettlementReminderService.shared.prestamosOverride = { puestos, _ in programados = puestos }
        var ajustes = Ajustes24()
        ajustes.general = true
        GroupSettlementReminderService.shared.sincronizarPrestamos(
            abierto.ficha.prestamos, persona: abierto.ficha.persona, grupoID: m.grupo.id, ajustes: ajustes)
        #expect(programados.map(\.id) == [GroupSettlementReminderService.idPrestamo(prestamo.id)])
        #expect(programados.first.map { calendario.isDate($0.fecha, inSameDayAs: enDiez) } == true)
    }
}
