//
//  LiveActivities24Logica.swift
//  Yala
//
//  Las decisiones de las tarjetas de Live Activities 2.4, sin ActivityKit ni SwiftData: qué botones lleva cada estado,
//  de qué color va la barra de un presupuesto, cuánto vive una tarjeta y qué pasa con la notificación de respaldo. Lo
//  fija `LiveActivities24LogicaTests`.
//

import Foundation

nonisolated enum LiveActivities24Logica {

    // MARK: - Duración (elección 5 de Jürgen)

    /// Una tarjeta que nadie toca vive 5 minutos; después sale la notificación de hoy.
    static let vidaSinUsar: TimeInterval = 5 * 60
    /// Una tarjeta usada enseña su resultado 2 minutos y se va.
    static let vidaDelResultado: TimeInterval = 2 * 60

    /// Qué pasa con la notificación de hoy cuando el caso puede abrir una tarjeta.
    enum Respaldo: Equatable {
        /// No se abrió la tarjeta (Live Activities apagadas en Ajustes de iOS, o iOS la rechazó): la notificación sale
        /// ahora, como hoy.
        case ahora
        /// La tarjeta está en pantalla: la notificación espera 5 minutos y se cancela si la tarjeta se usa.
        case diferida(TimeInterval)
    }

    static func respaldo(tarjetaAbierta: Bool) -> Respaldo {
        tarjetaAbierta ? .diferida(vidaSinUsar) : .ahora
    }

    /// Si un aviso puede salir como tarjeta. Solo cuando hoy saldría en el acto: con su interruptor apagado no sale nada,
    /// y dentro del silencio de noche (22:00–7:00 de fábrica) sale solo la notificación, aplazada y sin sonar.
    static func abreTarjeta(_ decision: DecisionAviso24) -> Bool {
        if case .ahora = decision { return true }
        return false
    }

    // MARK: - Apple Pay

    enum FaseApplePay: Equatable {
        case propuesta
        case guardado
        case devuelto
    }

    enum BotonesApplePay: Equatable {
        /// Sin monto: un solo «Poner el monto en Yala».
        case completarEnYala
        /// Falta la cuenta o la categoría: un solo «Aprobar en Yala». Guardar sin ellas no deja un registro completo.
        case completar
        /// Completo: «Editar» y «Guardar».
        case editarYGuardar
        /// Guardado: «Deshacer».
        case deshacer
        case ninguno
    }

    static func botonesApplePay(tieneMonto: Bool, tieneCuenta: Bool, tieneCategoria: Bool, fase: FaseApplePay)
        -> BotonesApplePay
    {
        switch fase {
        case .guardado: return .deshacer
        case .devuelto: return .ninguno
        case .propuesta:
            guard tieneMonto else { return .completarEnYala }
            guard tieneCuenta, tieneCategoria else { return .completar }
            return .editarYGuardar
        }
    }

    // MARK: - Monto corto de la isla (decisión 3 de la identidad, 13-dic-2026)

    /// El monto del lado derecho de la isla compacta, que tiene muy poco ancho. En la moneda principal va sin símbolo (el
    /// logo de la izquierda ya dice de quién es): con decimales por debajo de 1 000 («42.90», «954.50») y sin ellos desde
    /// 1 000, redondeado («1,255», «12,480»). Otra moneda lleva delante su código («USD 42.90»): su símbolo puede ser el
    /// mismo que el de la principal («$» es de seis monedas) y, sin él, se leería como si fuera de la principal. La
    /// pantalla bloqueada y la isla expandida siguen con el monto entero.
    static func montoCompacto(_ valor: Double, moneda: String, principal: String, locale: Locale = .current) -> String {
        let centimos = (abs(valor) * 100).rounded() / 100
        let entero = centimos >= 1_000
        let formateador = NumberFormatter()
        formateador.locale = locale
        formateador.numberStyle = .decimal
        formateador.minimumFractionDigits = entero ? 0 : 2
        formateador.maximumFractionDigits = entero ? 0 : 2
        let cifra = entero ? centimos.rounded() : centimos
        let numero = formateador.string(from: NSNumber(value: cifra)) ?? String(format: entero ? "%.0f" : "%.2f", cifra)
        let codigo = moneda.uppercased()
        return codigo == principal.uppercased() ? numero : "\(codigo) \(numero)"
    }

    // MARK: - Pago planificado

    enum FasePago: Equatable {
        case vence
        case pagado
        case deshecho
    }

    enum BotonesPago: Equatable {
        /// «Editar» y «Marcar pagado».
        case editarYMarcar
        /// Sin cuenta asignada: un solo «Elegir cuenta», que abre el mismo editor.
        case elegirCuenta
        case deshacer
        case ninguno
    }

    static func botonesPago(tieneCuenta: Bool, fase: FasePago) -> BotonesPago {
        switch fase {
        case .pagado: return .deshacer
        case .deshecho: return .ninguno
        case .vence: return tieneCuenta ? .editarYMarcar : .elegirCuenta
        }
    }

    /// Si un pago que vence hoy abre tarjeta. Un pago de grupo se paga en su formulario, uno de monto variable pide el
    /// monto, uno sin categoría no deja un registro completo y un ingreso no se «paga»: esos siguen con la notificación de
    /// hoy. La cuenta puede faltar: para eso está «Elegir cuenta».
    static func pagoAbreTarjeta(esDeGrupo: Bool, esIngreso: Bool, tieneCategoria: Bool, montoVariable: Bool) -> Bool {
        !esDeGrupo && !esIngreso && tieneCategoria && !montoVariable
    }

    // MARK: - Presupuesto

    /// Verde; naranja desde el 90 %; rosa al pasarse (elección 3 de Jürgen). «Pasarse» lo decide
    /// `BudgetRemainingLogic.isOver`, como la fila de Presupuestos, no el porcentaje: 1.800,004 de 1.800 no es pasarse.
    static func tramo(porcentaje: Double, pasado: Bool) -> TarjetaVivaTramo {
        if pasado { return .pasado }
        if porcentaje >= 90 { return .cerca }
        return .bien
    }

    /// Lo que llena la barra: el porcentaje, tope 1.
    static func progreso(porcentaje: Double) -> Double {
        min(max(porcentaje / 100, 0), 1)
    }

    // MARK: - Voz

    enum FaseVoz: Equatable {
        case escuchando
        case pausa
        case bandeja
        case error
    }

    enum BotonesVoz: Equatable {
        case cancelarYListo
        case seguir
        case ninguno
    }

    static func botonesVoz(_ fase: FaseVoz) -> BotonesVoz {
        switch fase {
        case .escuchando: return .cancelarYListo
        case .pausa: return .seguir
        case .bandeja, .error: return .ninguno
        }
    }

    /// La isla compacta de la voz: el reloj mientras escucha, «En pausa» parado y «✓» al terminar.
    static func vozTermina(_ fase: FaseVoz) -> Bool { fase == .bandeja || fase == .error }

    /// Una tarjeta activa cuya fecha de caducidad ya pasó: nadie la tocó en sus 5 minutos y su aviso ya salió.
    static func vencida(estado activa: Bool, staleDate: Date?, ahora: Date) -> Bool {
        guard activa, let staleDate else { return false }
        return staleDate <= ahora
    }

    // MARK: - Cierre al vencer (Apple Pay)

    /// Cuándo se retira de la pantalla una tarjeta de Apple Pay. A los 5 minutos la app está suspendida y no puede
    /// cerrarla, así que la tarjeta se da por terminada al abrirla y se le dice a iOS que la retire a su hora
    /// (`dismissalPolicy: .after`). Mientras tanto sigue en la pantalla bloqueada con sus botones.
    ///
    /// - Sin usar: a los 5 minutos de abrirse, cuando sale la notificación de respaldo. Ponerla al día (la app reconoció
    ///   el gasto) no le alarga la vida: la notificación no se mueve.
    /// - Usada («Guardar», «Deshacer»): enseña su resultado 2 minutos.
    static func retiroApplePay(abierta: Date, terminado: Bool, ahora: Date) -> Date {
        terminado ? ahora.addingTimeInterval(vidaDelResultado) : abierta.addingTimeInterval(vidaSinUsar)
    }

    /// Una tarjeta que sigue en pantalla (activa, o terminada y esperando su hora) y ya pasó su hora: la vuelta a primer
    /// plano la retira, por si iOS no lo hizo.
    static func retirarAlVolver(enPantalla: Bool, staleDate: Date?, ahora: Date) -> Bool {
        vencida(estado: enPantalla, staleDate: staleDate, ahora: ahora)
    }

    /// Si la tarjeta de un pago se pone al día con el borrador que creó la app. Solo mientras propone: un «Guardar» que
    /// esperaba a la app ya la puso en «Guardado».
    static func ponerAlDia(enPantalla: Bool, guardarPendiente: Bool) -> Bool {
        enPantalla && !guardarPendiente
    }
}
