//
//  TipoAviso24.swift
//  Yala
//
//  Notificaciones 2.4, parte 1 (propuesta B1 de Jürgen, 8-dic-2026): qué es cada aviso y qué hace. Solo suena lo que pide
//  algo a la persona; lo que solo informa no suena y se queda en Bandeja › Avisos. Puro: no toca el centro de
//  notificaciones ni el disco.
//

import Foundation
import UserNotifications

/// Los tres niveles del lenguaje visual de los avisos: acción (índigo), saber (ámbar) y registro (gris).
nonisolated enum NivelAviso24: String, Codable, Sendable, CaseIterable {
    /// Pide algo: aprobar, revisar, pagar, responder.
    case accion
    /// Conviene saberlo, pero no pide nada ahora.
    case saber
    /// Queda anotado: informes, recordatorios, actividad que no te toca.
    case registro
}

/// El interruptor de Perfil › Notificaciones que manda en un aviso.
nonisolated enum Interruptor24: String, Codable, Sendable, CaseIterable {
    case gastosPorRevisar
    case pagos
    case tarjeta
    case grupos
    case deudas
    case prestamos
    case presupuesto
    case sinAnotar
}

/// Cada aviso que Yala puede mandar. El `rawValue` se guarda en Bandeja › Avisos: no se renombra.
nonisolated enum TipoAviso24: String, Codable, Sendable, CaseIterable {
    /// Gasto capturado por Apple Pay o Siri, por revisar.
    case captura
    /// Movimiento del correo del banco, por revisar (llega por push).
    case banco
    /// Pago planificado cuyo borrador quedó listo para aprobar (nuevo en 2.4).
    case pagoAutomatico
    /// Un pago planificado vence hoy.
    case venceHoy
    /// Un pago planificado ya venció.
    case vencido
    /// Un pago planificado vence mañana o en N días.
    case venceProximo
    /// El resumen de pagos del día (B: se quita).
    case resumenPagos
    /// Pagar la tarjeta de crédito.
    case tarjeta
    /// Presupuesto entre el 50 y el 90 %.
    case presupuestoParcial
    /// Presupuesto al 100 %.
    case presupuestoSuperado
    /// Aviso inteligente (2.4, lote 3 de presupuestos): la predicción pasa el límite y quedan al menos 7 días.
    case presupuestoAPunto
    /// Aviso inteligente: va un 25 % o más por encima de lo normal a esta altura del mes.
    case presupuestoRitmoAlto
    /// Aviso inteligente: segundo mes seguido dentro del límite.
    case presupuestoBuenaRacha
    /// Resumen del día, de la semana o del mes.
    case informe
    /// «Si hoy no anotaste nada»: el recordatorio de cierre del día.
    case recordatorio
    /// Hora de comer y recordatorios personalizados: quedan anotados, no suenan.
    case recordatorioLibre
    /// Gasto de un grupo donde te toca pagar.
    case grupoTeToca
    /// Actividad del grupo que no te toca (varios cambios, un miembro nuevo).
    case grupoActividad
    /// Te pagaron en un grupo.
    case grupoTePagaron
    /// Alguien pide entrar a tu grupo.
    case grupoSolicitud
    /// Te aprobaron en un grupo.
    case grupoAprobado
    /// Presupuesto de un grupo.
    case grupoPresupuesto
    /// Una deuda de grupo que espera.
    case deuda
    /// El día acordado de un préstamo con una persona (2.4): solo a quien prestó.
    case prestamoPersona
    /// La prueba de Pro termina pronto.
    case pruebaPro
    /// El atajo de Apple Pay no pudo guardar el gasto.
    case errorAtajo
    /// «Aprobar» desde el aviso guardó el pago: la confirmación, sin sonar.
    case pagoGuardado
    /// «Aprobar» desde el aviso no pudo guardar: sigue en la Bandeja.
    case pagoNoAprobado
    /// Lo que no se reconoce: se trata como hasta 2.3 (suena).
    case otro

    var nivel: NivelAviso24 {
        switch self {
        case .captura, .banco, .pagoAutomatico, .venceHoy, .vencido, .tarjeta, .presupuestoSuperado,
             .grupoTeToca, .grupoSolicitud, .deuda, .pruebaPro, .pagoNoAprobado, .otro:
            return .accion
        case .venceProximo, .presupuestoParcial, .grupoTePagaron, .grupoAprobado, .grupoPresupuesto, .errorAtajo,
             .presupuestoAPunto, .presupuestoRitmoAlto, .prestamoPersona:
            return .saber
        case .resumenPagos, .informe, .recordatorio, .recordatorioLibre, .grupoActividad, .pagoGuardado,
             .presupuestoBuenaRacha:
            return .registro
        }
    }

    /// Si suena al momento (con los ajustes de fábrica). Lo demás va a la Bandeja sin sonar.
    var suena: Bool {
        switch self {
        case .captura, .banco, .pagoAutomatico, .venceHoy, .vencido, .tarjeta, .presupuestoSuperado,
             .grupoTeToca, .grupoSolicitud, .grupoAprobado, .deuda, .pruebaPro, .errorAtajo, .otro, .recordatorio,
             .pagoNoAprobado, .presupuestoAPunto:
            return true
        case .venceProximo, .resumenPagos, .presupuestoParcial, .informe, .recordatorioLibre, .grupoActividad,
             .grupoTePagaron, .grupoPresupuesto, .pagoGuardado, .presupuestoRitmoAlto, .presupuestoBuenaRacha,
             .prestamoPersona:
            return false
        }
    }

    /// Solo «vence hoy» y «vencido» atraviesan un Enfoque: es dinero que se pierde si se pasa.
    var esUrgente: Bool { self == .venceHoy || self == .vencido }

    /// El interruptor que lo apaga, o `nil` si solo lo apaga el interruptor general (prueba de Pro, error del atajo).
    var interruptor: Interruptor24? {
        switch self {
        case .captura, .banco: return .gastosPorRevisar
        case .pagoAutomatico, .venceHoy, .vencido, .venceProximo, .resumenPagos: return .pagos
        case .tarjeta: return .tarjeta
        case .grupoTeToca, .grupoActividad, .grupoTePagaron, .grupoSolicitud, .grupoAprobado, .grupoPresupuesto:
            return .grupos
        case .deuda: return .deudas
        case .prestamoPersona: return .prestamos
        case .presupuestoParcial, .presupuestoSuperado, .presupuestoAPunto, .presupuestoRitmoAlto,
             .presupuestoBuenaRacha:
            return .presupuesto
        case .recordatorio: return .sinAnotar
        case .informe, .recordatorioLibre, .pruebaPro, .errorAtajo, .pagoGuardado, .pagoNoAprobado, .otro: return nil
        }
    }

    /// Si se guarda en Bandeja › Avisos. Las capturas, el correo y el pago automático ya tienen su borrador en la
    /// Bandeja: no se repiten.
    var seGuardaEnAvisos: Bool {
        switch self {
        case .captura, .banco, .pagoAutomatico, .errorAtajo, .otro: return false
        default: return true
        }
    }

    /// Lo que vence se queda en Pendientes, en la franja «Por vencer», y no cuenta en el chip Avisos (variante B de las
    /// maquetas del chip, 14-dic-2026). Lo demás guardado va al chip Avisos. La prueba de Pro vence, pero no hay nada que
    /// guardar ni pagar en Yala: va a Avisos, como lo recomendado.
    var vaEnPendientes: Bool {
        switch self {
        case .venceHoy, .vencido, .venceProximo, .resumenPagos, .tarjeta: return true
        default: return false
        }
    }
}

/// Qué se hace con un aviso en un momento dado.
nonisolated enum DecisionAviso24: Equatable, Sendable {
    /// No se manda: su interruptor o el general están apagados.
    case noSeManda
    /// Se manda ahora, con este nivel de iOS.
    case ahora(Interrupcion24)
    /// Se aplaza al final del silencio y llega sin sonar.
    case aplazado(hasta: Date)
}

/// El nivel de interrupción de iOS, sin depender de `UNNotificationInterruptionLevel` en la lógica pura.
nonisolated enum Interrupcion24: String, Equatable, Sendable {
    case pasivo
    case activo
    case urgente

    var nivelDeIOS: UNNotificationInterruptionLevel {
        switch self {
        case .pasivo: return .passive
        case .activo: return .active
        case .urgente: return .timeSensitive
        }
    }

    /// Lo que `willPresent` deja ver con la app delante.
    var opcionesConLaAppDelante: UNNotificationPresentationOptions {
        switch self {
        case .pasivo: return [.list]
        case .activo, .urgente: return [.banner, .list, .sound, .badge]
        }
    }

    /// El `userInfo` guarda el nivel para que `willPresent` lo respete.
    static let claveUserInfo = "yala.avisos24.nivel"
    static let claveTipo = "yala.avisos24.tipo"
}

/// La decisión de cada aviso, con los ajustes y la hora. Es lo que fija «suenan 8, no 14».
nonisolated enum DecidirAviso24 {

    static func decidir(_ tipo: TipoAviso24, ajustes: Ajustes24, ahora: Date, calendar: Calendar = .current)
        -> DecisionAviso24
    {
        guard ajustes.general else { return .noSeManda }
        if let interruptor = tipo.interruptor, !ajustes.estaEncendido(interruptor) {
            // El informe no tiene interruptor propio aquí: lo gobierna su fila del editor (NotificationItem).
            return .noSeManda
        }
        guard tipo.suena else { return .ahora(.pasivo) }
        if ajustes.silencio.encendido, ajustes.silencio.contiene(ahora, calendar: calendar) {
            return .aplazado(hasta: ajustes.silencio.fin(despuesDe: ahora, calendar: calendar))
        }
        return .ahora(tipo.esUrgente ? .urgente : .activo)
    }

    /// Para un aviso programado a una hora (tarjeta, recordatorios): si cae dentro del silencio, se corre al final y no
    /// suena. Devuelve la hora efectiva y si debe sonar.
    static func programado(_ tipo: TipoAviso24, para fecha: Date, ajustes: Ajustes24, calendar: Calendar = .current)
        -> (fecha: Date, interrupcion: Interrupcion24)?
    {
        guard ajustes.general else { return nil }
        if let interruptor = tipo.interruptor, !ajustes.estaEncendido(interruptor) { return nil }
        guard tipo.suena else { return (fecha, .pasivo) }
        if ajustes.silencio.encendido, ajustes.silencio.contiene(fecha, calendar: calendar) {
            return (ajustes.silencio.fin(despuesDe: fecha, calendar: calendar), .pasivo)
        }
        return (fecha, tipo.esUrgente ? .urgente : .activo)
    }
}
