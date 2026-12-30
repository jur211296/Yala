//
//  PeriodoDeLaCuenta.swift
//  Yala
//
//  El período de la hoja de una cuenta (CTA-39, YAL-869): abre en el del Panel y se puede cambiar ahí, sin mover el Panel, como en
//  Yala web. Mientras no se elige otro, sigue al del Panel.
//

import SwiftUI

struct PeriodoDeLaCuenta: Equatable {
    struct Eleccion: Equatable {
        let periodo: DetailPeriod
        let rango: DateInterval?
    }

    /// Lo que la persona eligió en la hoja. `nil`: el del Panel.
    private(set) var elegido: Eleccion?

    func vigente(panel: DetailPeriod, rangoDelPanel: DateInterval?) -> Eleccion {
        elegido ?? Eleccion(periodo: panel, rango: rangoDelPanel)
    }

    mutating func elegir(_ periodo: DetailPeriod, rango: DateInterval? = nil) {
        elegido = Eleccion(periodo: periodo, rango: periodo == .custom ? rango : nil)
    }
}

extension PeriodoDeLaCuenta.Eleccion {
    var intervalo: DateInterval { periodo.dateInterval(customRange: rango) }
}

/// La píldora del período en la hoja, con el calendario de «Personalizado».
struct SelectorPeriodoDeLaCuenta: View {
    let vigente: PeriodoDeLaCuenta.Eleccion
    let fechas: (start: Date, end: Date)
    let onElegir: (DetailPeriod, DateInterval?) -> Void

    @State private var eligeFechas = false

    var body: some View {
        TrendsPeriodMenu(
            selectedPeriod: vigente.periodo,
            customDateRange: vigente.rango,
            onSelect: { onElegir($0, nil) },
            onCustomTapped: { eligeFechas = true },
            offersPayCycle: true,
            showsPayCycleDates: true,
            datesAlignment: .leading
        )
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("account_detail_period")
        .sheet(isPresented: $eligeFechas) {
            CustomPeriodPickerSheet(minDate: fechas.start, maxDate: fechas.end, currentRange: vigente.rango) { rango in
                onElegir(.custom, rango)
            }
        }
    }
}
