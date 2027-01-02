//
//  MontoConSignosLogic.swift
//  Yala
//
//  Sumar y restar en el monto de Nuevo registro («12+8.50» guarda 20.50). Las mismas reglas que la web
//  (`webapp/src/client/app/importe.ts`): solo suma y resta, el primer número no lleva signo, un signo al final aún no es
//  una cuenta nueva y el resultado se redondea al céntimo.
//

import Foundation

nonisolated enum MontoConSignosLogic {
    enum Signo: Character, CaseIterable {
        case mas = "+"
        /// El signo menos tipográfico: se ve del mismo ancho que «+». El guion del teclado se pasa a este al filtrar.
        case menos = "−"
    }

    /// Lo que hay escrito en el monto.
    enum Estado: Equatable {
        /// Un número suelto, o nada.
        case sinCuenta
        case resultado(Double)
        /// Da cero o menos: no se puede guardar.
        case noPositivo(Double)
        /// Dos signos seguidos pegados en medio («5+−3»): no se adivina.
        case noSeEntiende
    }

    static func esSigno(_ character: Character) -> Bool { Signo(rawValue: character) != nil }

    static func esCuenta(_ texto: String) -> Bool { texto.contains(where: esSigno) }

    // MARK: - Leer

    static func estado(_ texto: String, locale: Locale = .current) -> Estado {
        let limpio = normalizado(texto)
        guard esCuenta(limpio) else { return .sinCuenta }
        // «12+» y «12+.»: el último término está a medias. Vale lo de delante, para que el resultado no salte al escribir.
        var completo = Substring(limpio)
        if let ultimo = completo.lastIndex(where: esSigno), !completo[ultimo...].contains(where: \.isNumber) {
            completo = completo[..<ultimo]
        }
        var total = 0.0
        var signo = Signo.mas
        var termino = ""
        func sumar() -> Bool {
            guard termino.contains(where: \.isNumber) else { return false }
            let valor = AmountInputHelper.parseDecimal(termino, locale: locale)
            total += signo == .mas ? valor : -valor
            termino = ""
            return true
        }
        for character in completo {
            if let siguiente = Signo(rawValue: character) {
                guard sumar() else { return .noSeEntiende }
                signo = siguiente
            } else {
                termino.append(character)
            }
        }
        guard sumar() else { return .noSeEntiende }
        let redondeado = (total * 100).rounded() / 100
        // Cada número cabe en `Decimal`, pero la suma de dos enormes puede no caber, y eso cierra la app (`representable`).
        guard AmountInputHelper.representable(redondeado) != nil else { return .noSeEntiende }
        return redondeado > 0 ? .resultado(redondeado) : .noPositivo(redondeado)
    }

    /// El monto que se guarda. 0 si la cuenta no se puede guardar: el formulario lo trata como un monto que falta.
    static func monto(_ texto: String, locale: Locale = .current) -> Double {
        switch estado(texto, locale: locale) {
        case .sinCuenta: AmountInputHelper.parseDecimal(texto, locale: locale)
        case .resultado(let valor): valor
        case .noPositivo, .noSeEntiende: 0
        }
    }

    /// La cuenta cerrada, como queda al salir del campo: «12+8.50» pasa a «20.50». Lo que no se puede guardar se queda
    /// escrito, para corregirlo.
    static func cerrado(_ texto: String, locale: Locale = .current) -> String {
        guard case .resultado(let valor) = estado(texto, locale: locale) else { return texto }
        return AmountInputHelper.formatWithGrouping(valor, locale: locale)
    }

    // MARK: - Escribir

    /// Cada número pasa por el filtro de siempre (miles, un decimal, dos cifras). Un signo delante de todo se descarta, y
    /// de varios al final queda el último: tocar − después de + lo cambia.
    static func filtrar(_ texto: String) -> String {
        let limpio = normalizado(texto)
        guard esCuenta(limpio) else { return AmountInputHelper.filterAmountInput(limpio) }
        var salida = ""
        var termino = ""
        var signos = ""
        func cerrarTermino() {
            let numero = AmountInputHelper.filterAmountInput(termino)
            termino = ""
            guard !numero.isEmpty else { return }
            if !salida.isEmpty { salida += signos }
            signos = ""
            salida += numero
        }
        for character in limpio {
            if esSigno(character) {
                cerrarTermino()
                signos.append(character)
            } else {
                termino.append(character)
            }
        }
        cerrarTermino()
        if !salida.isEmpty, let ultimo = signos.last { salida.append(ultimo) }
        return salida
    }

    /// Los botones + y −: el signo va detrás de lo escrito. Sin nada escrito no hay a qué sumarle.
    static func agregar(_ signo: Signo, a texto: String) -> String {
        filtrar(texto + String(signo.rawValue))
    }

    private static func normalizado(_ texto: String) -> String {
        String(texto.map { character in
            switch character {
            case "-", "–", "－": Signo.menos.rawValue
            case "＋": Signo.mas.rawValue
            default: character
            }
        })
    }
}
