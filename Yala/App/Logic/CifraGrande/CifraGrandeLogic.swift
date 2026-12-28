//
//  CifraGrandeLogic.swift
//  Yala
//
//  La cifra grande de la app (opción C de Jürgen, 27-dic-2026, YAL-24): la persona elige una vez cuál ve en grande y vale
//  en el Panel, Estadísticas, Tendencias, Distribución y Registros. De fábrica, «Tu saldo hoy». Sustituye la decisión del
//  20-nov-2026 de enseñar siempre «Tu dinero hoy» en Estadísticas: el Panel decía una cifra y Estadísticas otra.
//
//  Aquí solo se decide CUÁL se enseña, con qué rótulo y con qué marca «≈». Ninguna cuenta nueva: el saldo y el dinero
//  llegan calculados, y «Te queda» es la resta de los ingresos y gastos que la pantalla ya enseña.
//

import Foundation
import SwiftData

/// Las tres cifras que se pueden ver en grande. El `rawValue` es lo que se guarda: no se renombra.
nonisolated enum CifraGrande: String, CaseIterable, Identifiable {
    /// «Tu saldo hoy»: todas las cuentas, con lo que se debe en las tarjetas.
    case saldo
    /// «Tu dinero hoy»: lo mismo, sin las tarjetas de crédito.
    case dinero
    /// «Te queda»: ingresos menos gastos del período.
    case queda

    static let deFabrica: CifraGrande = .saldo

    var id: String { rawValue }
}

/// Una cifra lista para pintar: el importe y si lleva «≈».
nonisolated struct CifraGrandeFigura: Equatable {
    let value: Double
    let isEstimate: Bool
}

enum CifraGrandeLogic {

    // MARK: - Qué importe

    /// «Te queda» de un período: los ingresos menos los gastos que la pantalla ya enseña. La marca «≈» es la del NETO, no
    /// la suma de las de sus dos lados: con dos lados grandes y poco dudosos, un neto pequeño puede ser muy dudoso.
    ///
    /// Menos de medio céntimo es cero: 100,30 − (50,10 + 50,20) da −1,4e-14, y el rótulo diría «Te pasaste por S/ 0.00».
    static func queda(income: Double, expense: Double, isEstimate: Bool) -> CifraGrandeFigura {
        let neto = income - expense
        return CifraGrandeFigura(value: abs(neto) < 0.005 ? 0 : neto, isEstimate: isEstimate)
    }

    /// Lo que se PINTA. Si a la persona no le queda, el rótulo ya dice «Te pasaste por», así que la cifra va sin signo.
    static func pintada(_ cifra: CifraGrande, _ figura: CifraGrandeFigura) -> CifraGrandeFigura {
        guard cifra == .queda else { return figura }
        return CifraGrandeFigura(value: abs(figura.value), isEstimate: figura.isEstimate)
    }

    /// La cifra del Panel, con el signo de su cálculo. `dinero` es `nil` cuando ninguna cuenta queda fuera: entonces el
    /// dinero y el saldo son el mismo importe.
    static func panel(
        _ cifra: CifraGrande,
        saldo: CifraGrandeFigura,
        dinero: CifraGrandeFigura?,
        periodo: PanelHeroPeriodData
    ) -> CifraGrandeFigura {
        switch cifra {
        case .saldo: return saldo
        case .dinero: return dinero ?? saldo
        case .queda:
            return queda(income: periodo.income, expense: periodo.expense, isEstimate: periodo.amountsAreApproximate)
        }
    }

    /// La línea chica del Panel enseña la otra cifra de hoy, para que el saldo nunca desaparezca: con el saldo en grande,
    /// el dinero; con otra en grande, el saldo. Sin cuentas fuera del dinero, saldo y dinero son lo mismo y no se repite.
    static func panelRepiteSaldoDebajo(_ cifra: CifraGrande, dineroEsOtroImporte: Bool) -> Bool {
        switch cifra {
        case .saldo: return false
        case .dinero: return dineroEsOtroImporte
        case .queda: return true
        }
    }

    /// La preferencia de cuentas con la que Estadísticas calcula su cifra viva (`StatsMoneyTodayLogic.figure`): la de la
    /// persona para el dinero, y todas encendidas para el saldo. Con todas encendidas el cálculo es el del saldo grande
    /// del Panel, y como la preferencia entra en la firma de la memoria, cada cifra guarda la suya. Con «Te queda» en
    /// grande se calcula el saldo: volver a él desde el menú no espera.
    static func cuentasQueSuman(_ cifra: CifraGrande, preferencia: String, cuentas: [UUID]) -> String {
        guard cifra != .dinero else { return preferencia }
        return PanelMoneyScopeLogic.encode(cuentas.reduce(into: [:]) { $0[$1] = true })
    }

    // MARK: - Qué rótulo

    /// El nombre de la cifra con su tiempo. El saldo y el dinero dicen «hoy» o «al cierre»; «Te queda» nombra el período
    /// si tiene nombre. Es también el título de cada opción del menú. En el Panel el saldo y el dinero no siguen al período:
    /// son siempre los de hoy.
    static func nombre(
        _ cifra: CifraGrande, period: DetailPeriod, isClosed: Bool, enElPanel: Bool = false
    ) -> String {
        let alCierre = isClosed && !enElPanel
        switch cifra {
        case .saldo: return alCierre ? CifraGrandeText.balanceAtClose : L10n.Panel.Hero.haveToday
        case .dinero: return StatsHeroCaption.moneyToday.text(isClosed: alCierre)
        case .queda:
            switch period {
            case .thisWeek: return CifraGrandeText.leftThisWeek
            case .thisMonth: return CifraGrandeText.leftThisMonth
            case .thisYear: return CifraGrandeText.leftThisYear
            case .lastMonth: return CifraGrandeText.leftLastMonth
            case .lastYear: return CifraGrandeText.leftLastYear
            case .last7Days, .last30Days, .payCycle, .lastPayCycle, .allTime, .custom:
                return isClosed ? CifraGrandeText.leftPast : CifraGrandeText.left
            }
        }
    }

    /// El nombre sin período, para «Configurar Panel»: «Tu saldo hoy», «Tu dinero hoy», «Te queda».
    static func nombreSinPeriodo(_ cifra: CifraGrande) -> String {
        nombre(cifra, period: .allTime, isClosed: false)
    }

    /// El rótulo de la cifra que se está enseñando: su nombre, salvo «Te pasaste por» (el texto de la nota de salud) cuando
    /// se gastó más de lo que entró.
    static func rotulo(
        _ cifra: CifraGrande, valor: Double, period: DetailPeriod, isClosed: Bool, enElPanel: Bool = false
    ) -> String {
        if cifra == .queda, valor < 0 { return L10n.SaludFinancieraDetalle.tePasastePor }
        return nombre(cifra, period: period, isClosed: isClosed, enElPanel: enElPanel)
    }
}

extension CifraGrande {
    /// Una línea que dice qué suma, para el menú.
    var explicacion: String {
        switch self {
        case .saldo: CifraGrandeText.balanceHint
        case .dinero: CifraGrandeText.moneyHint
        case .queda: CifraGrandeText.leftHint
        }
    }

    var icono: String {
        switch self {
        case .saldo: "building.columns"
        case .dinero: "banknote"
        case .queda: "calendar"
        }
    }

    /// El de las tarjetas de ayuda, relleno como los demás de esas hojas. `calendar.fill` no existe: saldría un hueco.
    var iconoDeAyuda: String {
        switch self {
        case .saldo: "building.columns.fill"
        case .dinero: "banknote.fill"
        case .queda: "calendar"
        }
    }
}
