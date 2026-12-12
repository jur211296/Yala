//
//  AsistentePrestamoCreador.swift
//  Yala
//
//  Guarda un préstamo del banco creado desde «Nuevo pago planificado» › «Préstamo del banco» (YAL-393): un pago
//  planificado mensual con los datos del préstamo, por el mismo ViewModel que el formulario, y, si se pidió, el ingreso del
//  desembolso. Lo usa también el formulario con «Es un préstamo» para el desembolso y la subcategoría.
//

import Foundation
import SwiftData

@MainActor
enum AsistentePrestamoCreador {

    /// Crea el préstamo. Sin aviso propio: el del asistente (tres días antes), como cualquier pago que se crea ahí. Se
    /// apaga solo al pagar la última cuota (`endDate`).
    // swiftlint:disable:next function_parameter_count
    static func crear(
        nombre: String,
        datos: PrestamoBancoLogic.Datos,
        borrador: PrestamoBorrador,
        cuentaID: PersistentIdentifier?,
        subcategoriaID: PersistentIdentifier?,
        extras: ScheduledPaymentWizardExtras,
        defaultCurrencyCode: String,
        in context: ModelContext,
        hoy: Date = .now,
        calendar: Calendar = .current
    ) throws -> ScheduledPayment {
        let viewModel = ScheduledPaymentEditorViewModel()
        viewModel.setContext(context, deletionService: EntityDeletionService.shared)
        let cuenta = AsistentePagoPlanificadoCreador.cuenta(cuentaID, moneda: nil, viewModel: viewModel, in: context)
        let subcategoria = subcategoriaID.flatMap { context.model(for: $0) as? Subcategory }
        let pagadas = borrador.pagadasAGuardar(hoy: hoy, calendar: calendar)
        let aviso = FirstScheduledPaymentFlowLogic.proposedReminder
        guard let id = viewModel.savePayment(
            existing: nil,
            name: nombre,
            amount: datos.cuotaPagada,
            note: "",
            currencyCode: cuenta?.currencyCode ?? defaultCurrencyCode,
            transactionType: TransactionType.expense.rawValue,
            paymentCategory: .recurring,
            account: cuenta,
            subcategory: subcategoria,
            selectedTags: [],
            isRecurring: true,
            recurrenceType: .monthly,
            recurrenceInterval: 1,
            paymentDate: PrestamoBancoLogic.proximoVencimiento(datos, pagadas: pagadas, calendar: calendar),
            dayOfMonth: borrador.diaDePago,
            selectedWeekdays: [],
            yearlyMonth: nil,
            yearlyDay: nil,
            endDate: PrestamoBancoLogic.ultimoVencimiento(datos, calendar: calendar),
            notifyOnDueDate: aviso.notifyOnDueDate,
            notifyDaysBefore: aviso.notifyDaysBefore,
            isActive: true,
            brandLogoID: .some(extras.brandLogoID),
            customLogoData: .some(extras.customLogoData),
            loan: .some(datos)
        ) else {
            throw PrimerosPasosPlanningError.notSaved
        }
        let descriptor = FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == id })
        guard let payment = try context.fetch(descriptor).first else { throw PrimerosPasosPlanningError.notSaved }
        if borrador.registrarDesembolso, let cuenta {
            registrarDesembolso(monto: datos.monto, cuenta: cuenta, fecha: borrador.fechaDesembolso, nombre: nombre,
                                context: context, hoy: hoy, calendar: calendar)
        }
        return payment
    }

    /// El dinero del préstamo como ingreso en la cuenta, con la fecha del desembolso (nunca futura) y la conversión a la
    /// divisa preferida ya escrita, como lo crea el formulario (molde `MetasServicio.registro`). Sin subcategoría: no es
    /// un ingreso del trabajo ni una venta, y la persona puede ponerle la suya. Devuelve si se guardó.
    @discardableResult
    static func registrarDesembolso(
        monto: Double, cuenta: Account, fecha: Date, nombre: String, context: ModelContext, hoy: Date = .now,
        calendar: Calendar = .current
    ) -> Bool {
        let centimos = CuotasCalculo.cents(abs(monto))
        guard centimos > 0 else { return false }
        let importe = Double(centimos) / 100
        // Nunca después de hoy: un desembolso es lo que ya llegó.
        let dia = min(calendar.startOfDay(for: fecha), calendar.startOfDay(for: hoy))
        let preferida = CurrencyDefaults.currentPreferred
        let conversion = CurrencyConverter.shared.convertChecked(
            Decimal(importe), from: cuenta.currencyCode, to: preferida, on: dia, context: context)
        let enPreferida = (conversion.amount as NSDecimalNumber).doubleValue
        let item = TransactionItem(date: dia, amount: importe, currencyCode: cuenta.currencyCode)
        item.note = L10n.PrestamoAsistente.desembolsoNota(nombre)
        item.account = cuenta
        item.exchangeRate = abs(enPreferida / importe)
        item.amountInPreferredCurrency = enPreferida
        item.preferredCurrencyCode = preferida
        item.isExchangeRateProvisional = !conversion.quality.isExact
        context.insert(item)
        do {
            try context.save()
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
            return true
        } catch {
            #if DEBUG
            print("AsistentePrestamoCreador: Error: saving the disbursement: \(error)")
            #endif
            context.delete(item)
            return false
        }
    }

    /// «Préstamos y créditos», la subcategoría sembrada de los préstamos, si la persona la tiene visible: con ella el pago
    /// sale en su sitio en Estadísticas y presupuestos. Sin ella, el préstamo se guarda sin subcategoría (como antes).
    static func subcategoriaDePrestamos(in context: ModelContext) -> Subcategory? {
        let nombre = L10n.Subcategory.loans
        do {
            let candidatas = try context.fetch(FetchDescriptor<Subcategory>())
                .filter { $0.isVisible && !$0.isAnySystem && $0.category?.isIncome == false && $0.name == nombre }
            return candidatas.first { $0.isDefaultSeed } ?? candidatas.first
        } catch {
            #if DEBUG
            print("AsistentePrestamoCreador: Error: loading subcategories: \(error)")
            #endif
            return nil
        }
    }
}
