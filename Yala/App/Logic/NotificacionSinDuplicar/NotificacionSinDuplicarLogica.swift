//
//  NotificacionSinDuplicarLogica.swift
//  Yala
//
//  Notificación sin duplicar (2.3): ¿el gasto que avisa esta notificación ya está en la Bandeja por otra fuente? Si calza
//  FUERTE con un pendiente (la misma regla con la que la Bandeja lo unirá: `InboxMatchLogic.decide`, sin copiarla), el
//  aviso dice «También te llegó por correo el gasto de S/ 69.00 en Benino, ya está unido» en vez de repetir «tienes un
//  gasto». Lo dudoso, lo que no calza, la misma fuente dos veces o un resumen que no se deja leer: el aviso sale como hoy.
//
//  Lo usan la extensión de notificaciones (push del correo del banco) y el atajo de Apple Pay (sentido inverso). Pura:
//  solo Foundation y el emparejador.
//

import Foundation

nonisolated enum NotificacionSinDuplicar {

    // MARK: - Lo que llega

    /// El gasto que avisa la notificación, visto por el emparejador.
    nonisolated struct Llegada: Equatable, Sendable {
        let fuente: InboxMatchLogic.Source
        /// Con signo: gasto negativo, ingreso positivo.
        let importe: Double
        let moneda: String?
        let fecha: Date
        let conHora: Bool
        let cuenta: UUID?
        let ultimos4: String?
        let comercio: String?
        /// El id del borrador del servidor, si lo hay (correo). Sirve para reconocer el mismo aviso repetido.
        let referencia: String?

        var miembro: ResumenBandeja.Miembro {
            ResumenBandeja.Miembro(fuente: fuente.rawValue, importe: importe, moneda: moneda, fecha: fecha,
                                   conHora: conHora, cuenta: cuenta, ultimos4: ultimos4, comercio: comercio)
        }
    }

    nonisolated enum Veredicto: Equatable, Sendable {
        /// Calza fuerte con el consumo de esa clave: el texto de unión.
        case unido(clave: String)
        /// Todo lo demás: el texto de siempre.
        case original
    }

    // MARK: - Decidir

    /// Qué texto lleva el aviso. `resumen == nil` (no hay, o no se dejó leer) es siempre `.original`.
    static func decidir(
        _ llegada: Llegada, resumen: ResumenBandeja?, predicciones: [PrediccionUnion] = [],
        calendar: Calendar = .current
    ) -> Veredicto {
        guard let resumen, llegada.importe != 0 else { return .original }
        // El mismo aviso repetido (APNs puede entregarlo dos veces): dice lo mismo que la primera vez.
        if let referencia = llegada.referencia,
           let ya = predicciones.first(where: { $0.referencia.lowercased() == referencia.lowercased() }),
           resumen.consumos.contains(where: { $0.clave == ya.clave }) {
            return .unido(clave: ya.clave)
        }

        var porID: [UUID: String] = [:]
        var consumos: [InboxMatchLogic.Consumption] = []
        for consumo in resumen.consumos {
            guard var armado = consumption(de: consumo) else { continue }
            // Lo que la extensión ya unió y la app aún no recogió ocupa su fuente en ese consumo.
            for prediccion in predicciones where prediccion.clave == consumo.clave {
                if let candidato = candidato(de: prediccion.miembro) { armado.absorb(candidato) }
            }
            porID[armado.id] = consumo.clave
            consumos.append(armado)
        }
        guard let llegando = candidato(de: llegada.miembro) else { return .original }
        // Otra moneda: la misma regla que la Bandeja, con las tasas exactas que dejó la app. Sin la del día, `nil`, y el
        // emparejador lo deja en «no casa»: el aviso sale aparte, nunca con una tasa inventada.
        let tasas = convertidorDeTasas(resumen.tasas, calendar: calendar)
        if case .join(let id) = InboxMatchLogic.decide(llegando, pending: consumos, rates: tasas, calendar: calendar),
           let clave = porID[id] {
            return .unido(clave: clave)
        }
        return .original
    }

    /// El conversor que ve la extensión: solo la tasa exacta del día de la fecha que se convierte, de la tabla del
    /// resumen. Cualquier otra cosa es `nil`.
    static func convertidorDeTasas(_ tasas: [ResumenBandeja.TasasDelDia]?, calendar: Calendar = .current)
        -> InboxMatchLogic.RateConverter {
        let tabla = tasas ?? []
        return { importe, desde, hacia, fecha in
            let dia = ResumenBandeja.clave(dia: fecha, calendar: calendar)
            guard let fila = tabla.first(where: { $0.dia == dia && $0.aMoneda == hacia.uppercased() }),
                  let factor = fila.factores[desde.uppercased()], factor.isFinite, factor > 0 else { return nil }
            return InboxMatchLogic.Conversion(amount: importe * factor, isExactRate: true)
        }
    }

    static func candidato(de miembro: ResumenBandeja.Miembro) -> InboxMatchLogic.Candidate? {
        guard let fuente = InboxMatchLogic.Source(rawValue: miembro.fuente) else { return nil }
        return InboxMatchLogic.Candidate(
            source: fuente, amount: miembro.importe, currencyCode: miembro.moneda, date: miembro.fecha,
            hasExactTime: miembro.conHora, accountID: miembro.cuenta, last4: miembro.ultimos4, merchant: miembro.comercio)
    }

    static func consumption(de consumo: ResumenBandeja.Consumo) -> InboxMatchLogic.Consumption? {
        guard let primero = consumo.miembros.first, let sostiene = candidato(de: primero) else { return nil }
        var armado = InboxMatchLogic.Consumption(sostiene)
        for miembro in consumo.miembros.dropFirst() {
            if let candidato = candidato(de: miembro) { armado.absorb(candidato) }
        }
        return armado
    }

    // MARK: - El push del correo del banco

    /// El `kind` del push del correo del banco (contrato con `gateway/src/mail/notify.ts`, igual que `AvisoBancoPush.kind`).
    static let kindCorreo = "bank-mail"

    /// Lo que trae el push del correo para emparejar (`yala.match`), o `nil` si no es ese push o le falta el importe.
    /// El importe y la fecha se leen como los lee la app al crear el borrador (`BankEmailDraftLogic.fields`): sin `kind`,
    /// gasto; la fecha, ese día a mediodía; una fecha ilegible o futura cae a la de llegada.
    static func llegada(dePush userInfo: [AnyHashable: Any], ahora: Date, calendar: Calendar = .current) -> Llegada? {
        guard let yala = userInfo["yala"] as? [AnyHashable: Any], yala["kind"] as? String == kindCorreo,
              let match = yala["match"] as? [AnyHashable: Any] else { return nil }
        let crudo: Double
        if let numero = match["amount"] as? Double {
            crudo = numero
        } else if let numero = match["amount"] as? NSNumber {
            crudo = numero.doubleValue
        } else {
            return nil
        }
        guard crudo.isFinite, crudo != 0 else { return nil }
        let magnitud = abs(crudo)
        let importe = (match["kind"] as? String) == "income" ? magnitud : -magnitud
        let moneda = (match["currency"] as? String).map { $0.uppercased() }.flatMap { $0.count == 3 ? $0 : nil }
        let comercio = (match["merchant"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return Llegada(
            fuente: .bankEmail, importe: importe, moneda: moneda,
            fecha: fechaDelCorreo(match["date"] as? String, llegada: ahora, calendar: calendar),
            conHora: false, cuenta: nil, ultimos4: match["last4"] as? String,
            comercio: (comercio?.isEmpty ?? true) ? nil : comercio,
            referencia: yala["mailDraftId"] as? String)
    }

    /// `YYYY-MM-DD` a mediodía local; ilegible o más de un día en el futuro, la de llegada. Mismo criterio que
    /// `BankEmailDraftLogic.date` (un test lo compara: si una cambia, el otro se pone rojo).
    static func fechaDelCorreo(_ iso: String?, llegada: Date, calendar: Calendar = .current) -> Date {
        guard let iso, iso.count == 10 else { return llegada }
        let partes = iso.split(separator: "-").compactMap { Int($0) }
        guard partes.count == 3 else { return llegada }
        var componentes = DateComponents()
        componentes.year = partes[0]
        componentes.month = partes[1]
        componentes.day = partes[2]
        componentes.hour = 12
        guard let fecha = calendar.date(from: componentes) else { return llegada }
        return fecha.timeIntervalSince(llegada) > 86_400 ? llegada : fecha
    }

    // MARK: - El texto

    /// La tabla de textos: `YalaNotificacionSinDuplicar/Resources/<idioma>.lproj/NotificacionSinDuplicar.strings`, que
    /// compilan la extensión y la app.
    static let tabla = "NotificacionSinDuplicar"

    nonisolated enum Clave {
        static let titulo = "notificacionSinDuplicar.titulo"
        static let correoGasto = "notificacionSinDuplicar.correo.gasto"
        static let correoGastoSinComercio = "notificacionSinDuplicar.correo.gastoSinComercio"
        static let correoIngreso = "notificacionSinDuplicar.correo.ingreso"
        static let correoIngresoSinComercio = "notificacionSinDuplicar.correo.ingresoSinComercio"
        static let applePayGasto = "notificacionSinDuplicar.applePay.gasto"
        static let applePayGastoSinComercio = "notificacionSinDuplicar.applePay.gastoSinComercio"

        static let todas = [titulo, correoGasto, correoGastoSinComercio, correoIngreso, correoIngresoSinComercio,
                            applePayGasto, applePayGastoSinComercio]
    }

    /// La clave del cuerpo y sus argumentos (importe ya formateado; comercio si lo hay).
    static func cuerpo(_ llegada: Llegada, importeTexto: String) -> (clave: String, argumentos: [String]) {
        let comercio = llegada.comercio.map { String($0.replacingOccurrences(of: "\n", with: " ").prefix(40)) } ?? ""
        let ingreso = llegada.importe > 0
        let clave: String
        switch (llegada.fuente, ingreso, comercio.isEmpty) {
        case (.applePay, _, false): clave = Clave.applePayGasto
        case (.applePay, _, true): clave = Clave.applePayGastoSinComercio
        case (_, true, false): clave = Clave.correoIngreso
        case (_, true, true): clave = Clave.correoIngresoSinComercio
        case (_, false, false): clave = Clave.correoGasto
        case (_, false, true): clave = Clave.correoGastoSinComercio
        }
        return comercio.isEmpty ? (clave, [importeTexto]) : (clave, [importeTexto, comercio])
    }

    /// «S/ 69.00» con la moneda del aviso, en el formato del teléfono; sin moneda, solo la cifra.
    static func importeTexto(_ importe: Double, moneda: String?, locale: Locale = .current) -> String {
        let magnitud = abs(importe)
        if let moneda {
            return magnitud.formatted(.currency(code: moneda).locale(locale).precision(.fractionLength(2)))
        }
        return magnitud.formatted(.number.locale(locale).precision(.fractionLength(2)))
    }

    /// El texto de unión, traducido con la tabla del `bundle` (el de la extensión o el de la app).
    static func textoDeUnion(_ llegada: Llegada, bundle: Bundle = .main, locale: Locale = .current)
        -> (titulo: String, cuerpo: String) {
        let partes = cuerpo(llegada, importeTexto: importeTexto(llegada.importe, moneda: llegada.moneda, locale: locale))
        let formato = bundle.localizedString(forKey: partes.clave, value: nil, table: tabla)
        let titulo = bundle.localizedString(forKey: Clave.titulo, value: nil, table: tabla)
        return (titulo, String(format: formato, arguments: partes.argumentos.map { $0 as CVarArg }))
    }

    /// La predicción que apunta la extensión cuando el aviso sale con el texto de unión.
    static func prediccion(_ llegada: Llegada, clave: String, ahora: Date) -> PrediccionUnion? {
        guard let referencia = llegada.referencia else { return nil }
        return PrediccionUnion(referencia: referencia, clave: clave, miembro: llegada.miembro, creadaEn: ahora)
    }
}
