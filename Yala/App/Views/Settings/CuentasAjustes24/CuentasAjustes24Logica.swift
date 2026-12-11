//
//  CuentasAjustes24Logica.swift
//  Yala
//
//  Cálculos puros de cuentas 2.4 (decisión de Jürgen del 2026-12-09, puntos 2 y 5 de las maquetas de cuentas 2.4):
//  cuánto del límite usa una tarjeta de crédito, el total de Ajustes › Cuentas en la divisa preferida y si desarchivar
//  varias cuentas a la vez cabe en el plan gratis.
//

import Foundation

enum CuentasAjustes24Logica {

    // MARK: - 2 · Lo que se debe de la tarjeta

    /// Cuánto del límite usa una tarjeta con este saldo: lo que se debe (el saldo en negativo) entre el límite guardado.
    /// Un saldo a favor no usa nada. `nil` sin límite de verdad (`LimiteTarjetaLogica.normalizado`).
    ///
    /// Se mide con el SALDO de la tarjeta, el que se lee encima («Por pagar»), y no con lo facturado de la hoja de la
    /// cuenta: dos cifras distintas en la misma tarjeta no se explicarían.
    static func usoDelLimite(saldo: Double, limite: Double?) -> HojaCuentaTarjetaLogica.UsoDeLinea? {
        guard let limite = LimiteTarjetaLogica.normalizado(limite) else { return nil }
        let debe = saldo < 0 && !CurrencyFormattingHelper.isShownAsZero(saldo) ? -saldo : 0
        return HojaCuentaTarjetaLogica.UsoDeLinea(usado: debe, limite: limite)
    }

    /// «41 %»: entero, en el idioma de la app. Pasarse del límite se dice tal cual («112 %»).
    static func porcentaje(_ fraccion: Double, locale: Locale) -> String {
        fraccion.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// Si una fila enseña el «% del límite»: tarjeta de crédito con límite, de una sola divisa y fuera de «Solo gastos»
    /// (ahí la cifra es lo gastado del período, no la deuda).
    static func muestraLimite(esTarjetaDeCredito: Bool, tieneLineas: Bool, soloGastos: Bool) -> Bool {
        esTarjetaDeCredito && !tieneLineas && !soloGastos
    }

    /// Lo que se lee en la fila de una tarjeta: lo que se debe en positivo («Por pagar»); el resto, el saldo con signo.
    static func importeMostrado(saldo: Double, esTarjetaDeCredito: Bool) -> Double {
        PanelAccountCardLogic.displayedValue(
            saldo,
            kind: PanelAccountCardLogic.amountKind(isExpensesOnlyMode: false, isCreditCard: esTarjetaDeCredito, value: saldo)
        )
    }

    // MARK: - 5 · El total de Ajustes › Cuentas

    struct SaldoDeCuenta: Equatable {
        let saldo: Double
        let divisa: String
        /// `Account.sumsInBalance`: una excluida no suma en el total (decidido el 2026-10-03).
        let sumaEnSaldo: Bool
    }

    struct Total: Equatable {
        let valor: Double
        /// La parte convertida con una tasa que no era exacta pesa en la cifra (`ApproximateMarkThreshold`).
        let esAproximado: Bool
    }

    /// La suma de las cuentas activas en la divisa preferida. Cada saldo en otra divisa se convierte con `convertir`, que
    /// devuelve el importe y si la tasa era exacta; `nil` si no hay tasa: esa cuenta no suma y el total se marca «≈».
    static func total(
        _ cuentas: [SaldoDeCuenta],
        divisaPreferida: String,
        convertir: (_ monto: Double, _ desde: String) -> (valor: Double, exacta: Bool)?
    ) -> Total {
        let destino = divisaPreferida.uppercased()
        var valor = 0.0
        var dudoso = 0.0
        var faltaTasa = false
        for cuenta in cuentas where cuenta.sumaEnSaldo {
            if cuenta.divisa.uppercased() == destino {
                valor += cuenta.saldo
                continue
            }
            // Sin tasa, esa cuenta no suma y el total siempre lleva «≈»: su importe está en otra divisa y no puede
            // entrar en la proporción (numerador y denominador van en la preferida).
            guard let convertido = convertir(cuenta.saldo, cuenta.divisa) else {
                faltaTasa = true
                continue
            }
            valor += convertido.valor
            if !convertido.exacta { dudoso += abs(convertido.valor) }
        }
        let marca = faltaTasa || ApproximateMarkThreshold.marks(approximate: dudoso, total: valor)
        return Total(valor: valor, esAproximado: marca)
    }

    // MARK: - 5 · Desarchivar varias

    enum Desarchivado: Equatable {
        /// Cabe: se desarchiva.
        case cabe
        /// Con el plan gratis pasaría del límite: se dice antes y se ofrece Pro. No se desarchiva ninguna.
        case pasaDelLimite(limite: Int)
    }

    /// Si devolver `seleccionadas` cuentas a Activas cabe con `activas` ya en uso. Pro no tiene límite.
    static func desarchivar(seleccionadas: Int, activas: Int, limite: Int?, esPro: Bool) -> Desarchivado {
        guard !esPro, let limite else { return .cabe }
        return activas + seleccionadas > limite ? .pasaDelLimite(limite: limite) : .cabe
    }
}
