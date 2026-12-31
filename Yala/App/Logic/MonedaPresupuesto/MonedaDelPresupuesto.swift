//
//  MonedaDelPresupuesto.swift
//  Yala
//
//  La moneda de un presupuesto, en el formulario y en el asistente (YAL-918, Jürgen, 30-dic-2026): al crear se propone la
//  principal de la persona, o la de la cuenta si el presupuesto es de una sola; la que se elige a mano se queda; y al
//  cambiarla, el límite pasa a ella al cambio de hoy, igual que los gastos. En la web, las mismas reglas en
//  `presupuestos/moneda.ts`.
//

import Foundation

nonisolated enum MonedaDelPresupuesto {

    /// La moneda al cambiar de cuentas. `deLasCuentas`: la de cada cuenta elegida; vacío, todas las cuentas.
    static func alCambiarCuentas(actual: String, elegidaAMano: Bool, principal: String, deLasCuentas: [String]) -> String {
        if elegidaAMano { return actual }
        return deLasCuentas.count == 1 ? deLasCuentas[0] : principal
    }
}

/// El límite que se ve en el campo, al cambiar de moneda. Convierte siempre desde lo que se escribió (o se cargó), no desde
/// lo ya convertido: ida y vuelta por tres monedas da el mismo número.
struct LimiteEnMoneda {
    private var escrito: (monto: Double, moneda: String)?
    private var mostrado: String?

    /// El texto del campo en la moneda `nueva`, con la tasa de hoy: la misma que usa lo gastado
    /// (`BudgetsViewModel.budgetAmountChecked`). Sin un monto escrito no hay nada que convertir.
    @MainActor
    mutating func cambiar(_ texto: String, de actual: String, a nueva: String,
                          converter: CurrencyConverting? = nil) -> String {
        guard actual != nueva else { return texto }
        // Se tecleó otro límite después del último cambio: desde ahora se convierte ese.
        if escrito == nil || mostrado != texto {
            escrito = (AmountInputHelper.parseDecimal(texto), actual)
        }
        guard let escrito, escrito.monto > 0 else {
            self.escrito = nil
            return texto
        }
        var monto = escrito.monto
        if escrito.moneda != nueva {
            let convertido = (converter ?? CurrencyConverter.shared).convertWithLatestRate(
                Decimal(escrito.monto), from: escrito.moneda, to: nueva)
            monto = max(0.01, NSDecimalNumber(decimal: convertido).doubleValue)
        }
        let resultado = AmountInputHelper.formatWithGrouping(monto)
        mostrado = resultado
        return resultado
    }
}
