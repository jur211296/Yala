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
        // Data widgets
        BalanceWidget()
        ExpenseWidget()
        CashFlowWidget()
        TopCategoriesWidget()
        TopSubcategoriesWidget()
        CategoriesPieWidget()
        SubcategoriesPieWidget()
        LatestRecordsWidget()
        ScheduledPaymentsWidget()
        BudgetsWidget()
        GroupsWidget()
        MonthSummaryWidget()  // extragrande: iPad (.systemExtraLarge) e iPhone con iOS 27 (.systemExtraLargePortrait)

        // Lock Screen widgets (accessory)
        AccessoryBalanceWidget()
        AccessoryExpenseWidget()
        AccessoryBudgetWidget()
        AccessoryNextPaymentWidget()

        // Quick action widgets
        QuickManualEntryWidget()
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
