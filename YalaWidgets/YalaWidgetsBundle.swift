//
//  YalaWidgetsBundle.swift
//  YalaWidgets
//
//  Widget Extension for Yala - includes WidgetKit widgets and Control Center widgets (iOS 18+).
//

import SwiftUI
import WidgetKit

@main
struct YalaWidgetsBundle: WidgetBundle {
    var body: some Widget {
        // La galería de la pantalla de inicio: ocho, en este orden (cards YAL-690 y YAL-693, `GaleriaDeInicioTests`)
        QuickManualEntryWidget()
        BalanceWidget()
        BudgetsWidget()
        ExpenseWidget()
        EnQueGastasWidget()
        ScheduledPaymentsWidget()
        GroupsWidget()
        MonthSummaryWidget()  // extragrande: iPad (.systemExtraLarge) e iPhone con iOS 27 (.systemExtraLargePortrait)

        // Lock Screen widgets (accessory)
        AccessoryBalanceWidget()
        AccessoryExpenseWidget()
        AccessoryBudgetWidget()
        AccessoryNextPaymentWidget()

        // Retirados de la galería de inicio (`disfavoredLocations`): siguen aquí para quien los tiene puestos
        CashFlowWidget()
        LatestRecordsWidget()
        TopCategoriesWidget()
        TopSubcategoriesWidget()
        CategoriesPieWidget()
        SubcategoriesPieWidget()
        QuickVoiceEntryWidget()
        QuickImageEntryWidget()

        // Live Activities 2.4: las tarjetas de la pantalla bloqueada y la isla
        TarjetaApplePayLiveActivity()
        TarjetaBancoCorreoLiveActivity()
        TarjetaPagoLiveActivity()
        TarjetaPresupuestoLiveActivity()
        TarjetaVozLiveActivity()

        // Control Center widgets (iOS 18+)
        if #available(iOS 18.0, *) {
            NewRecordControl()
            VoiceEntryControl()
            ImageEntryControl()
        }
    }
}
