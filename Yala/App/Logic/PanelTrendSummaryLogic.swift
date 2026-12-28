//
//  PanelTrendSummaryLogic.swift
//  Yala
//
//  La gráfica de saldo del Panel dice con palabras lo que compara (decisión 11 de la revisión 2.3, opción A + B):
//  el chip nombra la fecha del período anterior («+10.3 % vs 20 oct») y, debajo de la gráfica, una fila dice de dónde
//  partió el saldo y dónde está («1 nov S/ 68,203 → hoy S/ 64,690 · −5.2 %»). Desde el 19-nov-2026 «partió» es el saldo al
//  empezar el día 1, el mismo «Empezaste con» del flujo de caja. La escala no se toca: el eje sigue sin
//  arrancar en cero (opción C descartada); la fila da el tamaño real del cambio sin que haya que leer el eje.
//

import Foundation

enum PanelTrendSummaryLogic {

    /// De dónde partió la curva del período y dónde está.
    struct StartEnd: Equatable {
        let startDate: Date
        let startValue: Double
        let endDate: Date
        let endValue: Double
        /// El final es el saldo de hoy (el período lo cubre): la fila dice «hoy» en vez de la fecha.
        let endIsToday: Bool
        /// El cambio en %, contra el valor de partida. `nil` si se partió de 0 (no hay porcentaje que valga).
        let variation: Double?
    }

    /// La fila de inicio y fin. El final es el saldo vivo cuando el período cubre hoy (`liveAnchor`, la misma cifra que
    /// la cabecera de la tarjeta); si no, el último punto que no pasa de hoy. Con un solo día no hay recorrido que
    /// contar y no sale nada: la gráfica se queda con su punto suelto (decisión 10).
    ///
    /// El inicio es el saldo al EMPEZAR el período (`periodStartBalance`, el «Empezaste con» del flujo de caja) cuando se
    /// conoce (19-nov-2026): el primer punto de la curva es el cierre de su primer día y contaba lo movido ese día, así
    /// que el Panel decía «1 nov S/ 72,979» y el flujo de caja «Empezaste con S/ 64,345». Sin él, el primer punto.
    static func startEnd(
        rawPoints: [BarPoint],
        liveAnchor: BarPoint?,
        periodStartBalance: Double? = nil,
        today: Date,
        calendar: Calendar
    ) -> StartEnd? {
        guard let first = rawPoints.first else { return nil }
        let startOfToday = calendar.startOfDay(for: today)
        let end: BarPoint
        let endIsToday: Bool
        if let liveAnchor {
            end = liveAnchor
            endIsToday = true
        } else {
            guard let last = rawPoints.last(where: { calendar.startOfDay(for: $0.date) <= startOfToday }) else {
                return nil
            }
            end = last
            endIsToday = calendar.isDate(last.date, inSameDayAs: today)
        }
        guard calendar.startOfDay(for: end.date) > calendar.startOfDay(for: first.date) else { return nil }
        let startValue = periodStartBalance ?? first.value
        return StartEnd(
            startDate: first.date,
            startValue: startValue,
            endDate: end.date,
            endValue: end.value,
            endIsToday: endIsToday,
            variation: PreviousPeriodHelper.calculateVariation(currentAmount: end.value, previousAmount: startValue)
        )
    }

    /// El saldo al empezar el período: lo que había en las cuentas del saldo antes de su primer instante. Es la cuenta de
    /// «Empezaste con» del flujo de caja (`FlujoMotorMesEntrada.FuenteSaldo.saldos(antesDe:)`), no otra igual: con las
    /// cuentas del saldo del Panel sin filtro, las dos pantallas dan la misma cifra de inicio de mes.
    static func periodStartBalance(
        accounts: [Account],
        transactions: [TransactionItem],
        currencyCode: String,
        converter: any CurrencyConverting,
        periodStart: Date,
        now: Date,
        calendar: Calendar
    ) -> Double? {
        Self.periodStart(
            accounts: accounts, transactions: transactions, currencyCode: currencyCode, converter: converter,
            periodStart: periodStart, now: now, calendar: calendar
        )?.value
    }

    /// Ese saldo con su «≈»: `isApproximate` si lo convertido con una tasa que no era la de ese cierre pesa
    /// (`ApproximateMarkThreshold`).
    static func periodStart(
        accounts: [Account],
        transactions: [TransactionItem],
        currencyCode: String,
        converter: any CurrencyConverting,
        periodStart: Date,
        now: Date,
        calendar: Calendar
    ) -> (value: Double, isApproximate: Bool)? {
        let saldo = FlujoMotorMesEntrada.FuenteSaldo(
            accounts: accounts, transactions: transactions, currencyCode: currencyCode, converter: converter
        ).saldosValorados(antesDe: [periodStart], now: now, calendar: calendar)[periodStart]
        return saldo.map {
            ($0.total, ApproximateMarkThreshold.marks(approximate: $0.approximateMagnitude, total: $0.total))
        }
    }

    /// Una fecha corta de la gráfica: «20 oct»; con el año si no es el de hoy («20 nov 2025»), para que la comparación
    /// con el año anterior no se lea como de este año. En inglés el mes va con mayúscula («Oct 20»), como en el eje y el
    /// globo: la misma regla, `SmartAxisHelper.chartDateCased` (lote L29).
    static func shortDate(_ date: Date, today: Date, calendar: Calendar, locale: Locale) -> String {
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: today)
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.setLocalizedDateFormatFromTemplate(sameYear ? "dMMM" : "dMMMyyyy")
        return SmartAxisHelper.chartDateCased(formatter.string(from: date), locale: locale)
    }
}
