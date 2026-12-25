//
//  CompraEnCuotasService.swift
//  Yala
//
//  Guarda una compra en cuotas (Cuotas 2.4, lote P04): pasa a cuotas un gasto de tarjeta, las quita, o crea la compra
//  desde el chip Cuotas con el gasto en la fecha de la compra (decisión `registro_cuotas: C`). Las cuotas no crean pagos
//  planificados ni movimientos: solo cambian cómo la tarjeta factura la compra (`CreditCardStatementLogic`) y lo que dice
//  su aviso.
//

import Foundation
import SwiftData

@MainActor
enum CompraEnCuotasService {

    /// Una tarjeta de crédito se reconoce por su tipo.
    nonisolated static func esTarjeta(_ account: Account?) -> Bool {
        account?.type == AccountType.creditCard.rawValue
    }

    /// Las tarjetas de crédito que se pueden elegir (sin archivadas ni cuentas de sistema).
    static func tarjetas(context: ModelContext) -> [Account] {
        let descriptor = FetchDescriptor<Account>(sortBy: [SortDescriptor(\Account.name)])
        do {
            return try context.fetch(descriptor).filter {
                esTarjeta($0) && !$0.isArchived && !$0.isSystemAccount
            }
        } catch {
            #if DEBUG
            print("CompraEnCuotasService: Error: \(error)")
            #endif
            return []
        }
    }

    /// Las compras en cuotas guardadas, listas para el chip, con el registro de cada una. Cada compra lleva la principal
    /// de su tarjeta y su pago abierto (card YAL-397): una línea en otra divisa usa los días de corte y de pago de la
    /// principal, que es quien los guarda (`AccountCardLogic.ownsCardSettings`).
    static func compras(context: ModelContext, now: Date = .now,
                        calendar: Calendar = .current) -> [(compra: CuotasTarjetaLogic.Compra, record: PersistentIdentifier)] {
        let descriptor = FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.installmentCount != nil })
        do {
            let cuentas = try context.fetch(FetchDescriptor<Account>())
            let roles = cuentas.lineRoles
            let porID = Dictionary(cuentas.map { ($0.shortcutID, $0) }, uniquingKeysWith: { a, _ in a })
            func principal(de cuenta: Account) -> Account {
                if case .line(let principalID)? = roles[cuenta.shortcutID], let cabeza = porID[principalID] {
                    return cabeza
                }
                return cuenta
            }
            return try context.fetch(descriptor)
                .filter { !RecordPendingDeletion.shared.hides($0.persistentModelID, transferPairID: $0.transferPairID) }
                .compactMap { item in
                    let cabeza = item.account.map(principal(de:))
                    return compra(of: item, principal: cabeza, now: now, calendar: calendar)
                        .map { ($0, item.persistentModelID) }
                }
        } catch {
            #if DEBUG
            print("CompraEnCuotasService: Error: \(error)")
            #endif
            return []
        }
    }

    /// La compra en cuotas de un gasto. `principal` es la principal de su tarjeta (la cuenta misma si no es una línea):
    /// sus días dan el pago abierto con el que la lista cuenta la cuota de este pago.
    static func compra(of item: TransactionItem, principal: Account? = nil, now: Date = .now,
                       calendar: Calendar = .current) -> CuotasTarjetaLogic.Compra? {
        guard let account = item.account, esTarjeta(account),
              let terms = CreditCardReminderScheduler.installmentTerms(of: item)
        else { return nil }
        let cabeza = principal ?? account
        let pagoAbierto = CuotasTarjetaLogic.pagoAbierto(
            statementDay: cabeza.creditCardStatementDay, paymentDay: cabeza.creditCardPaymentDay, now: now,
            calendar: calendar)
        return CuotasTarjetaLogic.Compra(
            id: item.syncID ?? UUID(), titulo: CuotasTitulo.titulo(of: item), tarjetaID: account.shortcutID,
            tarjeta: account.name, moneda: account.currencyCode, fecha: item.date, terminos: terms,
            principalID: cabeza.shortcutID, pagoAbierto: pagoAbierto)
    }

    /// Pone las cuotas a un gasto ya guardado (o las cambia).
    @discardableResult
    static func aplicar(_ item: TransactionItem, cuotas: Int, tea: Double, primerPago: Date,
                        context: ModelContext, calendar: Calendar = .current) -> Bool {
        escribir(item, cuotas: cuotas, tea: tea, primerPago: primerPago, calendar: calendar)
        return guardar(context, compra: item)
    }

    /// Devuelve la compra a un gasto normal de la tarjeta.
    @discardableResult
    static func quitar(_ item: TransactionItem, context: ModelContext) -> Bool {
        item.installmentCount = nil
        item.installmentAnnualRate = nil
        item.installmentFirstDueDate = nil
        item.installmentPrepaidCount = nil
        return guardar(context, compra: item)
    }

    // MARK: - Adelantar cuotas (card YAL-598)

    /// La fecha desde la que se cuentan las cuotas que quedan por adelantar: el pago abierto de la tarjeta (el del último
    /// corte, que ya está facturado) o, sin días de corte y de pago, `now`. Una línea en otra divisa usa los días de su
    /// principal.
    static func referenciaDeAdelanto(_ item: TransactionItem, context: ModelContext, now: Date = .now,
                                     calendar: Calendar = .current) -> Date {
        guard let account = item.account else { return now }
        var cabeza = account
        do {
            let cuentas = try context.fetch(FetchDescriptor<Account>())
            if case .line(let principalID)? = cuentas.lineRoles[account.shortcutID],
               let principal = cuentas.first(where: { $0.shortcutID == principalID }) {
                cabeza = principal
            }
        } catch {
            #if DEBUG
            print("CompraEnCuotasService: Error: \(error)")
            #endif
        }
        return CuotasTarjetaLogic.pagoAbierto(statementDay: cabeza.creditCardStatementDay,
                                              paymentDay: cabeza.creditCardPaymentDay, now: now,
                                              calendar: calendar) ?? now
    }

    /// Cuántas cuotas de la compra se pueden adelantar hoy (0 si ninguna o si no es una compra en cuotas).
    static func pendientesDeAdelantar(_ item: TransactionItem, context: ModelContext, now: Date = .now,
                                      calendar: Calendar = .current) -> Int {
        guard let terms = CreditCardReminderScheduler.installmentTerms(of: item) else { return 0 }
        let referencia = referenciaDeAdelanto(item, context: context, now: now, calendar: calendar)
        return CompraEnCuotasLogic.pendientes(terms, referencia: referencia, calendar: calendar)
    }

    /// Adelanta las últimas `n` cuotas que faltan: suma `n` a las adelantadas y guarda, todo o nada. `false` si `n` no
    /// está en `1…pendientes` o si no se pudo guardar (y entonces no queda nada cambiado).
    @discardableResult
    static func adelantar(_ item: TransactionItem, cuotas n: Int, context: ModelContext, now: Date = .now,
                          calendar: Calendar = .current) -> Bool {
        guard let terms = CreditCardReminderScheduler.installmentTerms(of: item) else { return false }
        let referencia = referenciaDeAdelanto(item, context: context, now: now, calendar: calendar)
        guard let adelanto = CompraEnCuotasLogic.adelanto(terms, cuotas: n, referencia: referencia, calendar: calendar)
        else { return false }
        item.installmentPrepaidCount = adelanto.terminosDespues.cuotasAdelantadas
        return guardar(context, compra: item)
    }

    /// Deshace los adelantos: las cuotas vuelven a pagarse en su mes.
    @discardableResult
    static func deshacerAdelanto(_ item: TransactionItem, context: ModelContext) -> Bool {
        guard (item.installmentPrepaidCount ?? 0) > 0 else { return false }
        item.installmentPrepaidCount = nil
        return guardar(context, compra: item)
    }

    /// Crea la compra desde el chip: un gasto de la tarjeta en la fecha de la compra, entero, con sus cuotas.
    @discardableResult
    static func crear(nota: String, monto: Double, tarjeta: Account, subcategoria: Subcategory, fecha: Date,
                      cuotas: Int, tea: Double, primerPago: Date, context: ModelContext,
                      calendar: Calendar = .current) -> TransactionItem? {
        let amount = -abs(monto)
        let preferred = CurrencyDefaults.currentPreferred
        let outcome = CurrencyConverter.shared.convertChecked(
            Decimal(amount), from: tarjeta.currencyCode, to: preferred, on: fecha, context: context)
        let inPreferred = (outcome.amount as NSDecimalNumber).doubleValue
        let item = TransactionItem(date: fecha, amount: amount, currencyCode: tarjeta.currencyCode)
        let trimmed = nota.trimmingCharacters(in: .whitespacesAndNewlines)
        item.note = trimmed.isEmpty ? nil : trimmed
        item.account = tarjeta
        item.subcategory = subcategoria
        item.category = subcategoria.safeCategory
        item.exchangeRate = abs(amount) > 0.0001 ? abs(inPreferred / amount) : 1.0
        item.amountInPreferredCurrency = inPreferred
        item.preferredCurrencyCode = preferred
        item.isExchangeRateProvisional = !outcome.quality.isExact
        escribir(item, cuotas: cuotas, tea: tea, primerPago: primerPago, calendar: calendar)
        context.insert(item)
        return guardar(context, compra: item) ? item : nil
    }

    // MARK: - Cuotas elegidas antes de guardar (chip del registro, 3B y 2A del 11-dic-2026)

    /// El primer pago de unas cuotas con `mesesDeGracia` de gracia. Un gasto nuevo factura desde el corte de la compra;
    /// uno ya guardado que se pasa a cuotas hoy, desde el corte que aún no cerró (`primerPagoAlPasarACuotas`).
    static func primerPago(fechaCompra: Date, tarjeta: Account?, mesesDeGracia: Int, yaGuardada: Bool,
                           base: CompraEnCuotasLogic.BaseDeLaPrimeraCuota? = nil, hoy: Date = .now,
                           calendar: Calendar = .current) -> Date {
        primeraCuota(fechaCompra: fechaCompra, tarjeta: tarjeta, mesesDeGracia: mesesDeGracia, yaGuardada: yaGuardada,
                     base: base, hoy: hoy, calendar: calendar).pago
    }

    /// La primera cuota y su frase (decisión 4A): el mismo cálculo para el formulario y para lo que se guarda. Un gasto
    /// que aún no está guardado cuenta desde la compra; uno guardado, también desde hoy, salvo que sus cuotas guardadas
    /// ya contaran desde la compra (`base`, card YAL-389): entonces la gracia se suma sobre esa base y editar no mueve la
    /// primera cuota.
    static func primeraCuota(fechaCompra: Date, tarjeta: Account?, mesesDeGracia: Int, yaGuardada: Bool,
                             base: CompraEnCuotasLogic.BaseDeLaPrimeraCuota? = nil, hoy: Date = .now,
                             calendar: Calendar = .current) -> CompraEnCuotasLogic.PrimeraCuota {
        if yaGuardada, let base {
            return CompraEnCuotasLogic.primeraCuota(
                fechaCompra: fechaCompra, hoy: hoy, base: base, statementDay: tarjeta?.creditCardStatementDay,
                paymentDay: tarjeta?.creditCardPaymentDay, mesesDeGracia: mesesDeGracia, calendar: calendar)
        }
        return CompraEnCuotasLogic.primeraCuota(
            fechaCompra: fechaCompra, hoy: yaGuardada ? hoy : nil, statementDay: tarjeta?.creditCardStatementDay,
            paymentDay: tarjeta?.creditCardPaymentDay, mesesDeGracia: mesesDeGracia, calendar: calendar)
    }

    /// Lo que un registro guardado ya tiene, como lo enseña el chip: cuotas, TEA, base y meses de gracia leídos de su
    /// primera cuota guardada (`CompraEnCuotasLogic.baseGuardada`, lo mismo que carga «Editar cuotas»). Antes la gracia
    /// solo miraba hacia adelante desde la primera cuota que tocaría HOY y se acotaba a 3: una compra que ya iba por su
    /// cuota 2 salía con 0 y, al cambiar solo la TEA o las cuotas, la primera cuota saltaba al corte siguiente a hoy
    /// (card YAL-389).
    static func elegidas(de item: TransactionItem, hoy: Date = .now,
                         calendar: Calendar = .current) -> CuotasElegidas? {
        guard let terms = CreditCardReminderScheduler.installmentTerms(of: item) else { return nil }
        let guardada = CompraEnCuotasLogic.baseGuardada(
            primerPago: terms.primerPago, fechaCompra: item.date, hoy: hoy,
            statementDay: item.account?.creditCardStatementDay, paymentDay: item.account?.creditCardPaymentDay,
            calendar: calendar)
        // «La paso ahora» es el cálculo de siempre de un registro guardado: sin base.
        return CuotasElegidas(cuotas: min(max(terms.cuotas, 2), 60), tea: terms.tea,
                              mesesDeGracia: guardada.mesesDeGracia,
                              base: guardada.base == .yaIbaEnCuotas ? .yaIbaEnCuotas : nil)
    }

    /// Escribe las cuotas elegidas en el registro, SIN guardar: quien lo crea guarda después (la Bandeja al aprobar).
    static func escribir(_ elegidas: CuotasElegidas, en item: TransactionItem, yaGuardada: Bool,
                         hoy: Date = .now, calendar: Calendar = .current) {
        let primero = primerPago(fechaCompra: item.date, tarjeta: item.account, mesesDeGracia: elegidas.mesesDeGracia,
                                 yaGuardada: yaGuardada, base: elegidas.base, hoy: hoy, calendar: calendar)
        escribir(item, cuotas: elegidas.cuotas, tea: elegidas.tea, primerPago: primero, calendar: calendar)
    }

    /// Las de un borrador de la conciliación, con el primer pago del banco. SIN guardar.
    static func escribir(_ cuotas: CuotasDelBorrador, en item: TransactionItem, calendar: Calendar = .current) {
        escribir(item, cuotas: cuotas.cuotas, tea: cuotas.tea, primerPago: cuotas.primerPago, calendar: calendar)
    }

    /// Lo que sigue a guardar compras cuyas cuotas escribió otro (la Bandeja al aprobar): los intereses de los cortes que ya
    /// pasaron y el aviso de la tarjeta.
    static func trasGuardar(_ compras: [TransactionItem], context: ModelContext) {
        guard !compras.isEmpty else { return }
        for compra in compras {
            InteresCuotasService.reconciliar(context: context, avisa: false, recienGuardada: compra)
        }
        CreditCardReminderScheduler.shared.requestReplan()
    }

    /// Lo que pide el chip al guardar el formulario: poner, quitar o dejar las cuotas como estaban.
    @discardableResult
    static func aplicar(_ accion: CuotasChipLogic.AccionAlGuardar, en item: TransactionItem, yaGuardada: Bool,
                        context: ModelContext) -> Bool {
        switch accion {
        case .nada:
            return true
        case .quitar:
            return quitar(item, context: context)
        case .poner(let elegidas):
            escribir(elegidas, en: item, yaGuardada: yaGuardada)
            return guardar(context, compra: item)
        }
    }

    private static func escribir(_ item: TransactionItem, cuotas: Int, tea: Double, primerPago: Date,
                                 calendar: Calendar) {
        item.installmentCount = cuotas
        item.installmentAnnualRate = tea > 0 && tea.isFinite ? tea : nil
        item.installmentFirstDueDate = calendar.startOfDay(for: primerPago)
    }

    private static func guardar(_ context: ModelContext, compra: TransactionItem) -> Bool {
        do {
            try context.save()
            // Los intereses de cada corte (card YAL-400): otra TEA, otras cuotas o quitarlas cambian los que tocan.
            InteresCuotasService.reconciliar(context: context, avisa: false, recienGuardada: compra)
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
            CreditCardReminderScheduler.shared.requestReplan()
            return true
        } catch {
            #if DEBUG
            print("CompraEnCuotasService: Error: \(error)")
            #endif
            context.rollback()
            return false
        }
    }
}

// MARK: - El chip de cuotas del registro

/// Las cuotas elegidas en el chip antes de guardar (Nuevo registro y el editor de la Bandeja). El primer pago se calcula
/// al guardar, con la fecha y la tarjeta que tenga entonces el registro.
struct CuotasElegidas: Equatable {
    var cuotas: Int
    /// TEA en tanto por uno (0,455 = 45,5 %); 0 sin intereses.
    var tea: Double
    var mesesDeGracia: Int
    /// Desde dónde cuentan los meses de gracia de un registro cuyas cuotas guardadas ya contaban desde la compra
    /// («Ya iba en cuotas en el banco», `CompraEnCuotasService.elegidas(de:)`): con ella, editar las cuotas o la TEA desde
    /// el chip no mueve la primera cuota (card YAL-389). `nil` en un gasto nuevo, al pasarlo a cuotas y cuando lo guardado
    /// ya contaba desde hoy: el cálculo de siempre.
    var base: CompraEnCuotasLogic.BaseDeLaPrimeraCuota? = nil
}

/// Cuándo se ve el chip de cuotas y qué hace con el registro al guardar (3B y 2A, Jürgen, 11-dic-2026).
enum CuotasChipLogic {

    /// Solo con un gasto de tarjeta de crédito, sin grupo ni persona en «Yo», sin «Mi parte» y que no sea un ajuste de
    /// saldo: la misma regla que decide si el detalle ofrece «Pasar a cuotas».
    static func muestraChip(esGasto: Bool, esTransferencia: Bool, esTarjeta: Bool, tieneCompartido: Bool,
                            usaMiParte: Bool, esAjusteDeSaldo: Bool = false) -> Bool {
        esGasto && !esTransferencia && esTarjeta && !tieneCompartido && !usaMiParte && !esAjusteDeSaldo
    }

    /// Al cambiar de cuenta: si la nueva no es de crédito, las cuotas elegidas vuelven a 1 y sale el aviso.
    static func alCambiarCuenta(_ elegidas: CuotasElegidas?, nuevaEsTarjeta: Bool)
        -> (elegidas: CuotasElegidas?, avisa: Bool) {
        guard elegidas != nil, !nuevaEsTarjeta else { return (elegidas, false) }
        return (nil, true)
    }

    enum AccionAlGuardar: Equatable {
        case nada
        case poner(CuotasElegidas)
        case quitar
    }

    /// Qué se hace con las cuotas del registro al guardar. `iniciales` son las que el registro tenía al abrirlo (nil en
    /// uno nuevo): si nada cambió, no se reescriben, y el primer pago guardado se queda como estaba. Sin chip (ya no es un
    /// gasto de tarjeta), un registro con cuotas las pierde.
    static func accionAlGuardar(elegidas: CuotasElegidas?, iniciales: CuotasElegidas?, muestraChip: Bool,
                                teniaCuotas: Bool) -> AccionAlGuardar {
        guard muestraChip else { return teniaCuotas ? .quitar : .nada }
        if elegidas == iniciales, teniaCuotas == (iniciales != nil) { return .nada }
        guard let elegidas else { return teniaCuotas ? .quitar : .nada }
        return .poner(elegidas)
    }
}
