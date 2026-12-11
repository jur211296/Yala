//
//  PagoYaRegistradoLogicTests.swift
//  YalaTests
//
//  Card YAL-380 (11-dic-2026): cuándo un borrador pendiente de un pago planificado es, con certeza, la copia de una
//  ocurrencia que ya tiene su registro. Lógica pura, con fechas fijas.
//

import Foundation
import Testing
@testable import Yala

@Suite("Bandeja sin reaparecer · la regla de la copia")
struct PagoYaRegistradoLogicTests {

    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private func day(_ d: Int, month: Int = 12, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: d, hour: hour)) ?? .distantPast
    }

    /// Disney+ mensual, día 11, ya pagado el 11-dic y con la próxima fecha en el 11-ene (lo medido en producción).
    private func mensualPagado(recurrence: String = RecurrenceType.monthly.rawValue, weekdays: String? = nil,
                               next: Date? = nil, lastPaid: Date? = nil) -> ScheduledDraftOccurrenceLogic.Schedule {
        ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: true, recurrenceType: recurrence, recurrenceInterval: 1, dayOfMonth: 11,
            nextDueDate: next ?? day(11, month: 1 + 12), lastPaidDate: lastPaid ?? day(11), selectedWeekdays: weekdays)
    }

    private func copia(fecha: Date? = nil, editado: Bool = false, union: Bool = false,
                       grupo: Bool = false, adelanto: Bool = false) -> PagoYaRegistradoLogic.Borrador {
        let creado = day(11, hour: 11)
        return PagoYaRegistradoLogic.Borrador(
            fecha: fecha ?? day(11), createdAt: creado, updatedAt: editado ? creado.addingTimeInterval(60) : creado,
            tieneUnion: union, esDeGrupo: grupo, esAdelanto: adelanto)
    }

    /// Revisor con checklist, ronda 1: «Adelantar» el mismo día de una ocurrencia ya pagada va fechado en esa ocurrencia,
    /// pero es el pago adelantado de la siguiente.
    @Test func adelantoElDiaDeUnaOcurrenciaPagada_noSeQuita() {
        #expect(!PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(adelanto: true), schedule: mensualPagado(), pagoActivo: true,
            fechasDeRegistrosEnlazados: [day(11, hour: 12)], calendar: calendar))
    }

    @Test func planificadoYaPagado_registroElMismoDia_esCopia() {
        #expect(PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(), schedule: mensualPagado(), pagoActivo: true,
            fechasDeRegistrosEnlazados: [day(11, hour: 12)], calendar: calendar))
    }

    @Test func registroUnDiaAntes_enMensual_cuenta() {
        #expect(PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(), schedule: mensualPagado(), pagoActivo: true,
            fechasDeRegistrosEnlazados: [day(10, hour: 9)], calendar: calendar))
    }

    @Test func registroADosDias_noEsCerteza() {
        #expect(!PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(), schedule: mensualPagado(), pagoActivo: true,
            fechasDeRegistrosEnlazados: [day(13, hour: 9)], calendar: calendar))
    }

    @Test func sinRegistroEnlazado_noSeQuita() {
        #expect(!PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(), schedule: mensualPagado(), pagoActivo: true, fechasDeRegistrosEnlazados: [], calendar: calendar))
    }

    @Test func ocurrenciaSinPagar_noSeQuita() {
        // SUNAT: la próxima fecha sigue en el 10-dic y no hay fecha de pago.
        let sunat = ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: true, recurrenceType: RecurrenceType.monthly.rawValue, recurrenceInterval: 1, dayOfMonth: 10,
            nextDueDate: day(10), lastPaidDate: day(12, month: 11))
        #expect(!PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(fecha: day(10)), schedule: sunat, pagoActivo: true,
            fechasDeRegistrosEnlazados: [day(12, month: 11)], calendar: calendar))
    }

    @Test func fechaPagoQueNoLlegaALaOcurrencia_noSeQuita() {
        #expect(!PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(), schedule: mensualPagado(lastPaid: day(11, month: 11)), pagoActivo: true,
            fechasDeRegistrosEnlazados: [day(11, hour: 12)], calendar: calendar))
    }

    @Test func borradorFueraDelCalendario_retieneLaProxima_noSeQuita() {
        // El adelanto va fechado hoy (14-dic): retiene la próxima fecha, que no está pagada.
        #expect(!PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(fecha: day(14)), schedule: mensualPagado(), pagoActivo: true,
            fechasDeRegistrosEnlazados: [day(11, hour: 12)], calendar: calendar))
    }

    @Test func editadoPorLaPersona_noSeQuita() {
        #expect(!PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(editado: true), schedule: mensualPagado(), pagoActivo: true,
            fechasDeRegistrosEnlazados: [day(11, hour: 12)], calendar: calendar))
    }

    @Test func conAvisoDelBancoUnido_noSeQuita() {
        #expect(!PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(union: true), schedule: mensualPagado(), pagoActivo: true,
            fechasDeRegistrosEnlazados: [day(11, hour: 12)], calendar: calendar))
    }

    @Test func deGrupo_noSeQuita() {
        #expect(!PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(grupo: true), schedule: mensualPagado(), pagoActivo: true,
            fechasDeRegistrosEnlazados: [day(11, hour: 12)], calendar: calendar))
    }

    @Test func pagoDiario_soloCuentaElMismoDia() {
        let diario = mensualPagado(recurrence: RecurrenceType.daily.rawValue, next: day(12), lastPaid: day(11))
        #expect(PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(), schedule: diario, pagoActivo: true, fechasDeRegistrosEnlazados: [day(11, hour: 8)],
            calendar: calendar))
        // El registro del 10 es el de la ocurrencia del 10, no el de esta.
        #expect(!PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(), schedule: diario, pagoActivo: true, fechasDeRegistrosEnlazados: [day(10, hour: 8)],
            calendar: calendar))
    }

    @Test func unaSolaVez_yaPagadoYDesactivado_esCopia() {
        let unaVez = ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: false, recurrenceType: RecurrenceType.monthly.rawValue, recurrenceInterval: 1, dayOfMonth: 11,
            nextDueDate: day(11), lastPaidDate: day(11))
        #expect(PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(), schedule: unaVez, pagoActivo: false, fechasDeRegistrosEnlazados: [day(11, hour: 10)],
            calendar: calendar))
        #expect(!PagoYaRegistradoLogic.esCopiaDeUnPagoRegistrado(
            copia(), schedule: unaVez, pagoActivo: true, fechasDeRegistrosEnlazados: [day(11, hour: 10)],
            calendar: calendar))
    }
}
