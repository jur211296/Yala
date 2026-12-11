//
//  VentaCuotasService.swift
//  Yala
//
//  Guarda y lee las ventas en cuotas (2.4). Una venta es un pago planificado de ingreso, mensual, con `sale*`; cada
//  cobro es un registro de ingreso enlazado por `scheduledPaymentID`, el mismo enlace que deja la Bandeja al aprobar
//  el borrador de la cuota. No crea `SplitExpense` ni `SplitSettlement`: la otra persona no ve la venta.
//

import Foundation
import SwiftData

@MainActor
enum VentaCuotasService {

    struct Leida {
        let venta: VentaCuotasLogic.Venta
        let payment: ScheduledPayment
    }

    // MARK: - Leer

    /// Todas las ventas guardadas, con lo cobrado de cada una.
    static func ventas(context: ModelContext) -> [Leida] {
        let descriptor = FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.saleTotal != nil },
                                                           sortBy: [SortDescriptor(\ScheduledPayment.createdAt)])
        do {
            return try context.fetch(descriptor).compactMap { payment in
                guard let venta = venta(of: payment, context: context) else { return nil }
                return Leida(venta: venta, payment: payment)
            }
        } catch {
            #if DEBUG
            print("VentaCuotasService: Error: \(error)")
            #endif
            return []
        }
    }

    static func venta(of payment: ScheduledPayment, context: ModelContext) -> VentaCuotasLogic.Venta? {
        guard !payment.isDeleted, let total = payment.saleTotal, let cuotas = payment.saleInstallmentCount,
              let primera = payment.saleFirstDueDate, total > 0, cuotas > 0 else { return nil }
        let cobrado = cobros(of: payment, context: context).reduce(Int64(0)) {
            $0 + VentaCuotasLogic.centimos(max(0, $1.amount))
        }
        return VentaCuotasLogic.Venta(
            id: payment.id, titulo: payment.name, moneda: payment.currencyCode, total: total, cuotas: cuotas,
            primera: primera, cobrado: VentaCuotasLogic.centimosAMonto(cobrado),
            modo: VentaCuotasLogic.Modo(raw: payment.saleCountsAs), personaZoneID: payment.salePersonZoneID)
    }

    /// Los registros que cobraron algo de la venta (los de la Bandeja y los de «Cobré» / «Una parte»).
    static func cobros(of payment: ScheduledPayment, context: ModelContext) -> [TransactionItem] {
        let key: String? = payment.id.uuidString
        let descriptor = FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.scheduledPaymentID == key })
        do {
            return try context.fetch(descriptor).filter {
                !$0.isDeleted && !RecordPendingDeletion.shared.hides($0.persistentModelID,
                                                                     transferPairID: $0.transferPairID)
            }
        } catch {
            #if DEBUG
            print("VentaCuotasService: Error: \(error)")
            #endif
            return []
        }
    }

    /// Las personas que se pueden elegir: los grupos de dos de Compartido, sin archivados ni borrados.
    static func personas(context: ModelContext) -> [SplitGroup] {
        let descriptor = FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.isPerson },
                                                     sortBy: [SortDescriptor(\SplitGroup.name)])
        do {
            return try context.fetch(descriptor).filter { !$0.isArchived && !$0.isHiddenForAll && !$0.isDeleted }
        } catch {
            #if DEBUG
            print("VentaCuotasService: Error: \(error)")
            #endif
            return []
        }
    }

    static func nombrePersona(zoneID: String?, context: ModelContext) -> String? {
        guard let zoneID else { return nil }
        return personas(context: context).first { $0.cloudKitZoneID == zoneID }?.name
    }

    /// Las cuentas donde se puede cobrar (sin archivadas ni cuentas de sistema).
    static func cuentas(context: ModelContext) -> [Account] {
        let descriptor = FetchDescriptor<Account>(sortBy: [SortDescriptor(\Account.name)])
        do {
            return try context.fetch(descriptor).filter { !$0.isArchived && !$0.isSystemAccount }
        } catch {
            #if DEBUG
            print("VentaCuotasService: Error: \(error)")
            #endif
            return []
        }
    }

    // MARK: - Alta y edición

    struct Datos {
        var titulo: String
        var total: Double
        var cuotas: Int
        var primera: Date
        var cuenta: Account
        var subcategoria: Subcategory?
        var modo: VentaCuotasLogic.Modo
        var personaZoneID: String?
        var avisar: Bool
    }

    /// Crea la venta. La primera cuota marca el día del mes de todas.
    @discardableResult
    static func crear(_ datos: Datos, context: ModelContext, calendar: Calendar = .current) -> ScheduledPayment? {
        let montos = VentaCuotasLogic.montos(total: datos.total, cuotas: datos.cuotas)
        guard let primeraCuota = montos.first else { return nil }
        let primera = calendar.startOfDay(for: datos.primera)
        let payment = ScheduledPayment(
            name: datos.titulo, amount: primeraCuota, currencyCode: datos.cuenta.currencyCode,
            transactionType: "income", account: datos.cuenta, subcategory: datos.subcategoria,
            isRecurring: true, recurrenceType: "monthly", recurrenceInterval: 1, nextDueDate: primera,
            dayOfMonth: calendar.component(.day, from: primera), notifyOnDueDate: false, notifyDaysBefore: 0)
        escribir(payment, datos: datos, primera: primera)
        context.insert(payment)
        aplicarPendiente(payment, context: context, calendar: calendar)
        return guardar(context) ? payment : nil
    }

    /// Cambia lo que se puede cambiar de una venta ya empezada: nombre, persona, cómo cuenta, cuenta y aviso. Con algo
    /// cobrado, la cuenta nueva tiene que ser de la misma moneda: lo cobrado se suma en la moneda de la venta.
    @discardableResult
    static func editar(_ payment: ScheduledPayment, datos: Datos, context: ModelContext,
                       calendar: Calendar = .current) -> Bool {
        guard datos.cuenta.currencyCode == payment.currencyCode || cobros(of: payment, context: context).isEmpty
        else { return false }
        payment.name = datos.titulo
        payment.account = datos.cuenta
        payment.currencyCode = datos.cuenta.currencyCode
        payment.subcategory = datos.subcategoria
        escribir(payment, datos: datos, primera: calendar.startOfDay(for: datos.primera))
        aplicarPendiente(payment, context: context, calendar: calendar)
        return guardar(context)
    }

    private static func escribir(_ payment: ScheduledPayment, datos: Datos, primera: Date) {
        payment.saleTotal = datos.total
        payment.saleInstallmentCount = datos.cuotas
        payment.saleFirstDueDate = primera
        payment.saleCountsAs = datos.modo == .devolucion ? VentaCuotasLogic.Modo.devolucion.rawValue : nil
        payment.salePersonZoneID = datos.personaZoneID
        // El aviso de la venta es el suyo (9:00, nivel de préstamos); el genérico del pago planificado se apaga para
        // no avisar dos veces. `ventaAvisar` guarda la elección.
        payment.notifyOnDueDate = false
        payment.notifyDaysBefore = 0
        VentaAvisoPreferencia.fijar(datos.avisar, para: payment.id)
    }

    // MARK: - Cobrar

    /// Cobra `monto` de la venta en su cuenta: un registro de ingreso enlazado, con la fecha de hoy. Lo cobrado llena
    /// la cuota que toca; «Una parte» deja el resto en esa misma cuota y en su fecha.
    @discardableResult
    static func cobrar(_ payment: ScheduledPayment, monto: Double, fecha: Date = .now, context: ModelContext,
                       calendar: Calendar = .current) -> TransactionItem? {
        guard monto.isFinite, monto > 0, let account = payment.account else { return nil }
        let amount = VentaCuotasLogic.centimosAMonto(VentaCuotasLogic.centimos(monto))
        let preferred = CurrencyDefaults.currentPreferred
        let outcome = CurrencyConverter.shared.convertChecked(
            Decimal(amount), from: account.currencyCode, to: preferred, on: fecha, context: context)
        let inPreferred = (outcome.amount as NSDecimalNumber).doubleValue
        let item = TransactionItem(date: fecha, amount: amount, currencyCode: account.currencyCode)
        item.note = payment.name
        item.account = account
        item.subcategory = payment.subcategory
        item.category = payment.subcategory?.safeCategory
        item.exchangeRate = abs(amount) > 0.0001 ? abs(inPreferred / amount) : 1.0
        item.amountInPreferredCurrency = inPreferred
        item.preferredCurrencyCode = preferred
        item.isExchangeRateProvisional = !outcome.quality.isExact
        item.scheduledPaymentID = payment.id.uuidString
        context.insert(item)
        // La fecha pagada la deja `aplicarPendiente` en la última cuota cubierta del todo: con la de hoy, una cuota
        // atrasada quedaba por debajo de ella y el arranque de la Bandeja la saltaba sin dejar su borrador.
        // Se guarda antes de recalcular: así el cobro nuevo sale en el fetch de los cobros.
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("VentaCuotasService: Error: \(error)")
            #endif
            context.rollback()
            return nil
        }
        aplicarPendiente(payment, context: context, calendar: calendar)
        ajustarBorradores(de: payment, context: context, calendar: calendar)
        return guardar(context) ? item : nil
    }

    /// Lo que espera en la Bandeja para esta venta sigue a lo cobrado: el borrador de una cuota ya cubierta se retira
    /// (aprobarlo apuntaría otro ingreso y daría por cobrada la cuota siguiente), y el de la cuota que toca pide solo
    /// lo que falta de ella. Mismo criterio de ocurrencia que «Pagar ahora» (`ScheduledPaymentPayNow.draftForPaying`):
    /// el mes de la fecha del borrador.
    static func ajustarBorradores(de payment: ScheduledPayment, context: ModelContext,
                                  calendar: Calendar = .current) {
        let paymentID = payment.id.uuidString
        let borradores: [InboxDraft]
        do {
            borradores = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> { draft in
                draft.sourceScheduledPaymentID == paymentID && draft.statusRaw == "pending"
            }))
        } catch {
            #if DEBUG
            print("VentaCuotasService: Error: \(error)")
            #endif
            return
        }
        let mesQueToca = calendar.dateInterval(of: .month, for: payment.nextDueDate)?.start ?? payment.nextDueDate
        for borrador in borradores {
            let fecha = borrador.date ?? borrador.createdAt
            let mes = calendar.dateInterval(of: .month, for: fecha)?.start ?? fecha
            if !payment.isActive || mes < mesQueToca {
                context.delete(borrador)
            } else if mes == mesQueToca {
                borrador.amount = abs(payment.amount)
            }
        }
    }

    // MARK: - Reconciliar

    /// Deja el pago planificado diciendo la cuota que toca y lo que falta de ella. La Bandeja aprueba una cuota y
    /// avanza un mes, y su arranque avanza solo si ve un registro enlazado cerca de la fecha: un cobro parcial lo
    /// avanzaría de más. Esto lo devuelve a lo que dicen los cobros. Devuelve si cambió algo.
    @discardableResult
    static func aplicarPendiente(_ payment: ScheduledPayment, context: ModelContext,
                                 calendar: Calendar = .current) -> Bool {
        guard let venta = venta(of: payment, context: context) else { return false }
        let pendiente = VentaCuotasLogic.pendiente(venta, calendar: calendar)
        let ultima = CuotasCalculo.fecha(cuota: venta.cuotas, primera: venta.primera, calendar: calendar)
        var cambio = false
        if payment.nextDueDate != pendiente.proxima { payment.nextDueDate = pendiente.proxima; cambio = true }
        if VentaCuotasLogic.centimos(payment.amount) != VentaCuotasLogic.centimos(pendiente.monto) {
            payment.amount = pendiente.monto; cambio = true
        }
        if payment.isActive != pendiente.activa { payment.isActive = pendiente.activa; cambio = true }
        if payment.lastPaidDate != pendiente.ultimaCobrada { payment.lastPaidDate = pendiente.ultimaCobrada; cambio = true }
        if payment.endDate != ultima { payment.endDate = ultima; cambio = true }
        return cambio
    }

    /// Repasa todas las ventas y guarda solo si alguna cambió (al cargar Cuotas, Planificados o el Panel).
    static func reconciliarTodas(context: ModelContext, calendar: Calendar = .current) {
        var cambio = false
        for leida in ventas(context: context) where aplicarPendiente(leida.payment, context: context,
                                                                     calendar: calendar) {
            cambio = true
        }
        guard cambio else { return }
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("VentaCuotasService: Error: \(error)")
            #endif
            context.rollback()
        }
    }

    // MARK: - Borrar

    /// Borra la venta. Con `conCobros`, también los registros de lo ya cobrado; sin él, se quedan como ingresos
    /// sueltos (sin enlace).
    @discardableResult
    static func borrar(_ payment: ScheduledPayment, conCobros: Bool, context: ModelContext) -> Bool {
        for item in cobros(of: payment, context: context) {
            if conCobros { context.delete(item) } else { item.scheduledPaymentID = nil }
        }
        VentaAvisoPreferencia.fijar(nil, para: payment.id)
        context.delete(payment)
        return guardar(context)
    }

    private static func guardar(_ context: ModelContext) -> Bool {
        do {
            try context.save()
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
            GroupSettlementReminderService.shared.sincronizarVentas(context: context)
            return true
        } catch {
            #if DEBUG
            print("VentaCuotasService: Error: \(error)")
            #endif
            context.rollback()
            return false
        }
    }
}

/// Si la persona quiere el aviso del día de cada cuota. Vive en el dispositivo, como la hora de los avisos: el
/// recordatorio es solo para quien vende y no cambia nada de la venta.
enum VentaAvisoPreferencia {
    private static let clave = "ventasCuotas24.avisoApagado"

    /// Inyectable: los tests no escriben en `.standard` (`testing.md`).
    nonisolated(unsafe) static var almacen: UserDefaults = .standard

    static func avisa(_ id: UUID, defaults: UserDefaults = almacen) -> Bool {
        !(defaults.stringArray(forKey: clave) ?? []).contains(id.uuidString)
    }

    static func fijar(_ avisar: Bool?, para id: UUID, defaults: UserDefaults = almacen) {
        var apagados = Set(defaults.stringArray(forKey: clave) ?? [])
        if avisar == false { apagados.insert(id.uuidString) } else { apagados.remove(id.uuidString) }
        defaults.set(apagados.sorted(), forKey: clave)
    }
}

extension VentaCuotasService {
    /// Tu nombre en el grupo de dos de la persona: lo que firma el recordatorio («Jürgen te vendió…»). Vacío si no
    /// se puede leer.
    static func miNombre(zoneID: String?, context: ModelContext) -> String {
        guard let zoneID else { return "" }
        do {
            return try GroupExpenseService.resolveCurrentUserMember(inZone: zoneID, context: context)?.displayName ?? ""
        } catch {
            #if DEBUG
            print("VentaCuotasService: Error: \(error)")
            #endif
            return ""
        }
    }

    /// La venta por su `id`.
    static func payment(id: UUID, context: ModelContext) -> ScheduledPayment? {
        var descriptor = FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first
        } catch {
            #if DEBUG
            print("VentaCuotasService: Error: \(error)")
            #endif
            return nil
        }
    }
}
