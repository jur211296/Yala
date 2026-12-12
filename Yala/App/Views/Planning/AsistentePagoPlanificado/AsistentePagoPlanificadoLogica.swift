//
//  AsistentePagoPlanificadoLogica.swift
//  Yala
//
//  Las reglas, sin vista, del asistente de «Nuevo pago planificado» (encargo del 17-nov): las preguntas, cuándo se puede
//  seguir, los días que se ofrecen y lo que pasa al formulario con «Usar formulario». Las respuestas son las de Primeros
//  pasos (`FirstScheduledPaymentFlowLogic`: tipo, frecuencia y aviso), y se guarda por el mismo camino
//  (`PrimerosPasosPlanningCreator.createScheduledPayment`). La vista es `AsistentePagoPlanificadoView`; lo respondido
//  vive en `AsistentePagoPlanificadoEstado`.
//

import Foundation
import SwiftData

enum AsistentePagoPlanificadoLogica {
    typealias Tipo = FirstScheduledPaymentFlowLogic.Kind
    typealias Frecuencia = FirstScheduledPaymentFlowLogic.Frequency
    typealias Aviso = FirstScheduledPaymentFlowLogic.Reminder

    enum Paso: String, Hashable, CaseIterable {
        /// ¿Qué pagas cada cierto tiempo? (el tipo: una subcategoría) y «Es una suscripción».
        case tipo
        /// ¿Cómo lo llamamos?
        case nombre
        /// ¿De qué cuenta sale? (encargo del 7-dic-2026): justo antes del monto, porque el monto va en su moneda. Llega
        /// con la cuenta que propone el formulario; una tarjeta con líneas elige aquí la moneda. Solo con alguna cuenta.
        case cuenta
        /// ¿Cuánto pagas cada vez? y «Cambia cada vez». En un préstamo, «¿Cuánto te prestaron?».
        case monto
        /// Préstamo del banco (YAL-393): ¿Qué tasa te cobran? (TEA o «Sin intereses»).
        case prestamoTasa
        /// Préstamo: ¿En cuántas cuotas lo pagas?
        case prestamoCuotas
        /// Préstamo: ¿Qué día del mes pagas?
        case prestamoDia
        /// Préstamo: ¿Cuándo vence la primera cuota?
        case prestamoPrimera
        /// Préstamo: ¿Cuántas cuotas llevas pagadas? Solo si la primera ya pasó.
        case prestamoPagadas
        /// Préstamo: ¿Tu banco te cobra otra cuota? (opcional).
        case prestamoCuotaBanco
        /// Préstamo: ¿Registramos el dinero que recibiste? (por defecto, no).
        case prestamoDesembolso
        /// ¿Es un gasto compartido? (No, solo mío / un grupo). Solo con algún grupo activo (encargo del 21-nov).
        case compartido
        /// ¿Cómo lo dividen? (moneda y división). Solo si se eligió un grupo.
        case reparto
        /// ¿Cada cuánto toca pagar?
        case frecuencia
        /// ¿Qué día? (del mes, de la semana, la fecha del año o la del único pago).
        case dia
        /// ¿Te avisamos antes de que toque pagar?
        case aviso
        /// ¿Algo más? (descripción, etiquetas, fecha de fin, activo), con todo ya puesto: «Siguiente» siempre.
        case algoMas
        /// ¿Lo creamos así? (el resumen, que crea).
        case resumen
    }

    /// Las preguntas, en orden. «¿Es un gasto compartido?» solo aparece con algún grupo activo y «¿Cómo lo dividen?»
    /// solo con un grupo elegido; «¿Qué día?» cambia de forma con la frecuencia. Lo compartido va tras el monto porque
    /// el monto es el total que se divide. «¿De qué cuenta sale?», solo si hay alguna cuenta que elegir.
    /// Un préstamo del banco (YAL-393) cambia las preguntas: tras el monto van las suyas, y no se pregunta si es
    /// compartido, la frecuencia, el día genérico, el aviso ni «¿Algo más?» (es mensual, tuyo, con el aviso de siempre y
    /// termina solo). «¿Cuántas llevas pagadas?», solo si la primera cuota ya pasó.
    static func pasos(tieneGrupos: Bool, conGrupo: Bool, tieneCuentas: Bool = true,
                      esPrestamo: Bool = false, primeraPasada: Bool = false) -> [Paso] {
        Paso.allCases.filter { paso in
            if esPrestamo { return esPasoDePrestamo(paso, tieneCuentas: tieneCuentas, primeraPasada: primeraPasada) }
            switch paso {
            case .cuenta: return tieneCuentas
            case .compartido: return tieneGrupos
            case .reparto: return tieneGrupos && conGrupo
            case .prestamoTasa, .prestamoCuotas, .prestamoDia, .prestamoPrimera, .prestamoPagadas,
                 .prestamoCuotaBanco, .prestamoDesembolso:
                return false
            default: return true
            }
        }
    }

    private static func esPasoDePrestamo(_ paso: Paso, tieneCuentas: Bool, primeraPasada: Bool) -> Bool {
        switch paso {
        case .tipo, .nombre, .monto, .prestamoTasa, .prestamoCuotas, .prestamoDia, .prestamoPrimera,
             .prestamoCuotaBanco, .prestamoDesembolso, .resumen:
            return true
        case .cuenta: return tieneCuentas
        case .prestamoPagadas: return primeraPasada
        case .compartido, .reparto, .frecuencia, .dia, .aviso, .algoMas: return false
        }
    }

    /// Sin grupos: lo que ve quien no comparte gastos.
    static var pasos: [Paso] { pasos(tieneGrupos: false, conGrupo: false) }

    /// Lo contestado, para decidir si «Siguiente» se enciende.
    struct Respuestas: Equatable {
        var tieneTipo = false
        var nombre = ""
        /// Hay una cuenta elegida (llega la propuesta).
        var tieneCuenta = true
        var monto: Double?
        var frecuencia: Frecuencia = .monthly
        var diaDelMes = 1
        var fecha: Date = .now
        /// Se eligió un grupo en «¿Es un gasto compartido?».
        var conGrupo = false
        /// Con grupo: la división está elegida y cuadra.
        var repartoListo = false
        /// «Termina» encendido, con su fecha.
        var fin: Date?
        /// Se eligió «Préstamo del banco» (YAL-393).
        var esPrestamo = false
        /// Préstamo: hay TEA escrita o «Sin intereses».
        var prestamoTasaLista = true
        /// Préstamo: la cuota del banco está vacía o es un importe.
        var prestamoCuotaBancoValida = true
        /// Préstamo: todo lo del préstamo está y da una cuota.
        var prestamoListo = false
    }

    static func puedeSeguir(en paso: Paso, _ r: Respuestas, hoy: Date = .now, calendar: Calendar = .current) -> Bool {
        switch paso {
        case .tipo:
            return r.tieneTipo || r.esPrestamo
        case .nombre:
            return !nombreLimpio(r.nombre).isEmpty
        case .cuenta:
            return r.tieneCuenta
        case .monto:
            return montoValido(r.monto)
        case .frecuencia, .aviso, .compartido:
            return true
        case .prestamoTasa:
            return r.prestamoTasaLista
        case .prestamoCuotaBanco:
            return r.prestamoCuotaBancoValida
        case .prestamoCuotas, .prestamoDia, .prestamoPrimera, .prestamoPagadas, .prestamoDesembolso:
            return true
        case .reparto:
            return !r.conGrupo || r.repartoListo
        case .algoMas:
            return finValido(r, hoy: hoy, calendar: calendar)
        case .dia:
            return diaValido(r, hoy: hoy, calendar: calendar)
        case .resumen where r.esPrestamo:
            return !nombreLimpio(r.nombre).isEmpty && montoValido(r.monto) && r.prestamoListo
        case .resumen:
            // Todo lo obligatorio, por si algo se vació al volver atrás.
            return r.tieneTipo && !nombreLimpio(r.nombre).isEmpty && montoValido(r.monto)
                && diaValido(r, hoy: hoy, calendar: calendar) && (!r.conGrupo || r.repartoListo)
                && finValido(r, hoy: hoy, calendar: calendar)
        }
    }

    /// La fecha de fin, si se puso, desde hoy en adelante (como el formulario).
    static func finValido(_ r: Respuestas, hoy: Date = .now, calendar: Calendar = .current) -> Bool {
        guard let fin = r.fin else { return true }
        return calendar.startOfDay(for: fin) >= calendar.startOfDay(for: hoy)
    }

    static func nombreLimpio(_ nombre: String) -> String {
        nombre.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func montoValido(_ monto: Double?) -> Bool {
        FirstBudgetFlowLogic.isValidLimit(monto)
    }

    /// El día del mes entre 1 y 31; «Una vez», de hoy en adelante (como el formulario de un pago nuevo). Semana y año
    /// valen siempre.
    static func diaValido(_ r: Respuestas, hoy: Date = .now, calendar: Calendar = .current) -> Bool {
        switch r.frecuencia {
        case .monthly: return FirstScheduledPaymentFlowLogic.isValidMonthDay(r.diaDelMes)
        case .weekly, .yearly: return true
        case .once: return calendar.startOfDay(for: r.fecha) >= calendar.startOfDay(for: hoy)
        }
    }

    // MARK: - Lo sugerido

    /// Los días del mes que se ofrecen: los atajos de Primeros pasos y el de hoy, que es el que llega elegido (el
    /// formulario de un pago nuevo también arranca en hoy).
    static func diasDelMes(hoy: Date = .now, calendar: Calendar = .current) -> [Int] {
        let deHoy = calendar.component(.day, from: hoy)
        return Array(Set(FirstScheduledPaymentFlowLogic.monthDayShortcuts + [deHoy])).sorted()
    }

    /// Lo que llega elegido en cada pregunta: hoy (día del mes, de la semana y fecha), mensual y el aviso tres días
    /// antes. «Es una suscripción», encendido si se abrió desde la pestaña Suscripciones.
    static func borradorInicial(
        esSuscripcion: Bool,
        hoy: Date = .now,
        calendar: Calendar = .current
    ) -> FirstScheduledPaymentDraft {
        var draft = FirstScheduledPaymentDraft()
        draft.isSubscription = esSuscripcion
        draft.frequency = .monthly
        draft.dayOfMonth = calendar.component(.day, from: hoy)
        draft.weekday = calendar.component(.weekday, from: hoy)
        draft.date = calendar.startOfDay(for: hoy)
        draft.reminder = FirstScheduledPaymentFlowLogic.proposedReminder
        return draft
    }

    // MARK: - Al formulario

    /// Lo respondido, tal cual lo recibe el formulario. Un monto o un tipo aún sin contestar no se pasan, y el aviso solo
    /// si se llegó a contestar (el formulario tiene el suyo por defecto). Lo de las preguntas aún no vistas llega con lo
    /// sugerido, que es lo mismo con que arranca el formulario (hoy, mensual).
    static func alFormulario(
        _ draft: FirstScheduledPaymentDraft,
        monto: Double?,
        respondidos: Set<Paso>,
        compartido: ScheduledPaymentGroupPrefill? = nil,
        extras: ScheduledPaymentWizardExtras = ScheduledPaymentWizardExtras(),
        prestamo: PrestamoBorrador? = nil,
        calendar: Calendar = .current
    ) -> ScheduledPaymentWizardPrefill {
        let aviso: Aviso? = respondidos.contains(.aviso) ? (draft.reminder ?? Aviso.none) : nil
        return ScheduledPaymentWizardPrefill(
            name: nombreLimpio(draft.name),
            amount: montoValido(monto) ? monto : nil,
            isVariableAmount: draft.isVariableAmount,
            isSubscription: draft.isSubscription,
            subcategoryID: draft.subcategoryID,
            isRecurring: draft.frequency.isRecurring,
            recurrenceType: draft.frequency.recurrenceType,
            dayOfMonth: draft.dayOfMonth,
            weekday: draft.weekday,
            date: calendar.startOfDay(for: draft.date),
            notifyOnDueDate: aviso?.notifyOnDueDate,
            notifyDaysBefore: aviso?.notifyDaysBefore,
            group: compartido,
            extras: extras,
            prestamo: prestamo
        )
    }

    // MARK: - La cuenta y su moneda

    /// La moneda en que se escribe el monto: la del reparto si es compartido (el monto es el total que se divide), si
    /// no la de la cuenta elegida, y sin cuenta la de siempre. Es la misma con que se guarda el pago
    /// (`AsistentePagoPlanificadoCreador`).
    static func monedaDelMonto(cuenta: String?, reparto: String?, porDefecto: String) -> String {
        reparto ?? cuenta ?? porDefecto
    }

    /// La moneda con que llega marcado «¿Cómo lo dividen?»: la de la cuenta elegida, para que no se contradigan; sin
    /// cuenta, la del grupo.
    static func monedaDelReparto(cuenta: String?, grupo: String) -> String {
        cuenta ?? grupo
    }

    /// La cuenta que va con una moneda (al cambiar la del reparto): la elegida si ya es de esa moneda; si no, la
    /// propuesta de esa moneda; si tampoco, la primera de esa moneda; y si no hay ninguna, `nil` (como el formulario).
    static func cuenta<C: Equatable>(
        para codigo: String, elegida: C?, propuesta: C?, cuentas: [C], moneda: (C) -> String
    ) -> C? {
        if let elegida, moneda(elegida) == codigo { return elegida }
        if let propuesta, moneda(propuesta) == codigo { return propuesta }
        return cuentas.first { moneda($0) == codigo }
    }

    // MARK: - Lo compartido

    /// El pago compartido que se guarda, con lo elegido en «¿Cómo lo dividen?». `nil` sin grupo, sin monto o con la
    /// división sin elegir.
    static func compartido(
        _ reparto: AsistentePagoPlanificadoReparto, monto: Double?
    ) -> ScheduledPaymentGroupPrefill? {
        guard let zona = reparto.grupoZona, let monto, montoValido(monto), reparto.listo else { return nil }
        return ScheduledPaymentGroupPrefill(
            groupZoneID: zona, currencyCode: reparto.moneda, totalAmount: monto, splitType: reparto.tipo,
            participantIDs: reparto.participantes, values: reparto.valores)
    }
}
