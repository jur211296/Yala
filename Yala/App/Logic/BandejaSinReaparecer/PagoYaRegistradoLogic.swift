//
//  PagoYaRegistradoLogic.swift
//  Yala
//
//  Encargo «Que los pagos ya registrados no reaparezcan en la Bandeja como pendientes» (card YAL-380, 11-dic-2026).
//
//  Medido en producción ese día: un segundo dispositivo de la cuenta abrió Yala sin haber bajado aún lo último de la
//  nube y `processDuePayments` creó, en una sola pasada, el borrador de pagos que el teléfono principal ya había pagado
//  horas antes (Disney+, Supabase, Prime Video) o que ya tenía pendiente (SUNAT). Esos borradores subieron a la nube y
//  bajaron al teléfono principal, y nada los quitaba: los barridos que existían solo miraban ocurrencias SALTADAS
//  (`archiveDraftsOfDismissedOccurrences`) y pendientes IDÉNTICOS entre sí (`mergeIdenticalPendingDrafts`).
//
//  Esta lógica dice cuándo un borrador PENDIENTE de un pago planificado es, con certeza, la copia de una ocurrencia que
//  ya tiene su registro. Lógica pura: el cableado con SwiftData vive en `ScheduledPaymentDraftService`.
//

import Foundation

enum PagoYaRegistradoLogic {

    /// Lo que la regla necesita del borrador pendiente. Sin `@Model` para probarla sin contexto.
    struct Borrador: Equatable {
        /// La fecha del borrador (`date ?? createdAt`).
        let fecha: Date
        let createdAt: Date
        let updatedAt: Date
        /// Si absorbió un aviso del banco u otra fuente (`joinRecordRaw != nil`): trae datos reales y no es una copia.
        let tieneUnion: Bool
        /// Gasto de grupo recurrente: su ciclo es otro (el formulario de grupo borra el borrador al aprobar).
        let esDeGrupo: Bool
        /// «Adelantar» desde Planificación (`createAdvancedDraft`): va fechado hoy y, si hoy es una ocurrencia ya pagada,
        /// se leería como copia de esa ocurrencia, cuando es el pago adelantado de la siguiente (revisor con checklist).
        var esAdelanto: Bool = false
    }

    /// La marca que deja «Adelantar» en `InboxDraft.originReasonKey`, columna que ya viaja por iCloud y por la nube. No es
    /// un `DraftOriginReason`: esos los pintan las hojas de grupo como aviso.
    static let marcaDeAdelanto = "scheduled.advance"

    /// Cuánto puede pasar entre el alta y la última edición para que el borrador siga siendo el que creó la app: una
    /// copia que nadie tocó. Uno editado por la persona es trabajo suyo y no se quita.
    static let margenSinEditar: TimeInterval = 1

    /// Si `borrador` es la copia de una ocurrencia que ya está pagada y registrada, y por tanto se puede quitar sin
    /// preguntar. Hacen falta las TRES cosas, y por eso no quita nada dudoso:
    ///
    /// 1. **Es una copia sin tocar**: sin unión con otra fuente, sin editar, no es de grupo y no es un adelanto.
    /// 2. **El pago dice que esa ocurrencia ya pasó**: la ocurrencia que retiene el borrador
    ///    (`ScheduledDraftOccurrenceLogic.heldOccurrence`) queda antes de la próxima fecha —o el pago es de una sola vez y
    ///    ya se desactivó— y la fecha de pago llega a ella. Un borrador fechado fuera del calendario del pago (editado, o
    ///    el adelanto fechado hoy) retiene la próxima fecha, que no está pagada: no se toca.
    /// 3. **Existe el registro**: un movimiento enlazado al pago (`scheduledPaymentID`) fechado en esa ocurrencia. El
    ///    mismo día; con un día de margen a cada lado solo cuando las ocurrencias están a una semana o más (mensual,
    ///    anual, semanal de un día), porque en un pago diario o semanal de varios días ese margen alcanza a la
    ///    ocurrencia de al lado.
    static func esCopiaDeUnPagoRegistrado(
        _ borrador: Borrador,
        schedule: ScheduledDraftOccurrenceLogic.Schedule,
        pagoActivo: Bool,
        fechasDeRegistrosEnlazados: [Date],
        calendar: Calendar = .current
    ) -> Bool {
        guard !borrador.tieneUnion, !borrador.esDeGrupo, !borrador.esAdelanto,
              borrador.updatedAt.timeIntervalSince(borrador.createdAt) <= margenSinEditar else { return false }

        let ocurrencia = ScheduledDraftOccurrenceLogic.heldOccurrence(
            draftDate: borrador.fecha, schedule: schedule, calendar: calendar)
        let proxima = calendar.startOfDay(for: schedule.nextDueDate)
        let yaPaso = ocurrencia < proxima || (!schedule.isRecurring && !pagoActivo)
        guard yaPaso, let pagado = schedule.lastPaidDate,
              calendar.startOfDay(for: pagado) >= ocurrencia else { return false }

        let margen = margenDeDias(schedule)
        return fechasDeRegistrosEnlazados.contains { fecha in
            let dia = calendar.startOfDay(for: fecha)
            guard let dias = calendar.dateComponents([.day], from: ocurrencia, to: dia).day else { return false }
            return abs(dias) <= margen
        }
    }

    /// Días de margen entre el registro y la ocurrencia: 0 cuando las ocurrencias pueden quedar a un día.
    static func margenDeDias(_ schedule: ScheduledDraftOccurrenceLogic.Schedule) -> Int {
        guard schedule.isRecurring else { return 1 }
        if schedule.recurrenceType == RecurrenceType.daily.rawValue { return 0 }
        if schedule.recurrenceType == RecurrenceType.weekly.rawValue,
           ScheduledPaymentDateCalculator.parseWeekdays(schedule.selectedWeekdays).count > 1 { return 0 }
        return 1
    }
}
