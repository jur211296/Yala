//
//  SaldoInicialEnCuotasService.swift
//  Yala
//
//  Guarda, cambia y deshace una parte del saldo inicial de una tarjeta pasada a cuotas (card YAL-399). Qué es una parte y
//  cómo se reparte el dinero lo dice `SaldoInicialEnCuotasLogic`; aquí solo se escribe. Cada operación deja la suma del
//  saldo inicial y sus partes igual que antes, al céntimo, y guarda una sola vez: si el guardado falla, se deshace todo.
//
//  Cada escritura anota en el saldo inicial qué partes tiene ya descontadas, junto con su importe (card YAL-741). Al
//  sincronizar, `completarPendientes` descuenta las que pasó otro teléfono sin conexión. Un saldo de antes, sin anotar, ya
//  cuadra y no se toca: se anota la primera vez que se cambian sus cuotas.
//
//  Devolver una parte y editar el saldo inicial reemplazan su fila por otra (`rehacer`, YAL-748): así sobreviven aunque otro
//  teléfono, sin conexión, guarde la fila de antes el último. Dos filas a la vez se funden en `completar`.
//

import Foundation
import SwiftData

@MainActor
enum SaldoInicialEnCuotasService {

    nonisolated static func esParte(_ item: TransactionItem) -> Bool {
        SaldoInicialEnCuotasLogic.esParte(balanceAdjustmentType: item.balanceAdjustmentType,
                                          installmentCount: item.installmentCount)
    }

    static func ofrecePasar(_ item: TransactionItem) -> Bool {
        SaldoInicialEnCuotasLogic.ofrecePasar(balanceAdjustmentType: item.balanceAdjustmentType,
                                              esTarjeta: CompraEnCuotasService.esTarjeta(item.account),
                                              amount: item.amount)
    }

    /// El saldo inicial de la cuenta (la línea de la tarjeta) a la que pertenece `item`.
    static func saldoInicial(de account: Account?) -> TransactionItem? {
        guard let account else { return nil }
        return (account.transactions ?? []).first {
            !$0.isDeleted && $0.balanceAdjustmentType == SaldoInicialEnCuotasLogic.tipoSaldoInicial
        }
    }

    /// Las partes en cuotas de una cuenta.
    nonisolated static func partes(de account: Account?) -> [TransactionItem] {
        guard let account else { return [] }
        return (account.transactions ?? []).filter { !$0.isDeleted && esParte($0) }
    }

    // MARK: - Lo que pasó otro teléfono

    /// Descuenta de cada saldo inicial las partes que llegaron de otro teléfono y su importe aún no tiene. Idempotente: si
    /// no falta nada, no escribe ni guarda. Con una descarga de iCloud en curso no hace nada; la siguiente vez lo hará.
    @discardableResult
    static func completarPendientes(context: ModelContext, importQuiescent: Bool? = nil) -> Bool {
        guard importQuiescent ?? iCloudSyncService.shared.isImportQuiescent else { return false }
        do {
            let saldos = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.balanceAdjustmentType == "initial_balance" && $0.metaRef != nil }))
            // Las cuentas antes de empezar: fundir borra saldos, y leer un `@Model` borrado aborta.
            var cuentas: [PersistentIdentifier: Account] = [:]
            for saldo in saldos { if let account = saldo.account { cuentas[account.persistentModelID] = account } }
            var cambio = false
            let funde = !hayAlgoPresentado()
            for account in cuentas.values where completar(account, funde: funde, context: context) { cambio = true }
            return cambio ? guardar(context) : false
        } catch {
            #if DEBUG
            print("SaldoInicialEnCuotasService: Error: \(error)")
            #endif
            return false
        }
    }

    /// Fundir borra un registro que podría estar abierto en su hoja: espera a la vez siguiente. Los tests lo sustituyen.
    static var hayAlgoPresentado: @MainActor () -> Bool = { ModalPresentationProbe.isAnythingPresented }

    /// Lo mismo, para una cuenta, antes de enseñar o cambiar sus cuotas. No funde: la pantalla puede tener abierto el saldo
    /// que sobra. `false` solo si no se pudo guardar.
    @discardableResult
    static func completarPendientes(de account: Account?, context: ModelContext) -> Bool {
        completar(account, funde: false, context: context) ? guardar(context) : true
    }

    /// Sin guardar. Con dos saldos iniciales en la cuenta se funden si alguno nació en lugar de otro; si no (duplicados por
    /// limpiar), o con una divisa a medio cambiar, no se sabe de cuál descontar: no se toca nada.
    private static func completar(_ account: Account?, funde: Bool, context: ModelContext) -> Bool {
        guard let account else { return false }
        let saldos = (account.transactions ?? []).filter {
            !$0.isDeleted && $0.balanceAdjustmentType == SaldoInicialEnCuotasLogic.tipoSaldoInicial
        }
        guard saldos.count == 1 || funde, let (saldo, descontado) = elegido(saldos) else { return false }
        let sobran = saldos.filter { $0 !== saldo }
        for sobrante in sobran { context.delete(sobrante) }
        let suyas = partes(de: account)
        let marcas = suyas.filter { $0.currencyCode == saldo.currencyCode }
            .compactMap { SaldoInicialEnCuotasLogic.Marca($0.metaRef) }
            .filter { $0.cuenta == account.shortcutID }
        let pendiente = SaldoInicialEnCuotasLogic.pendiente(
            descontado: descontado, partes: marcas, presentes: Set(suyas.map { identidad(de: $0, en: account).clave }))
        let amount = SaldoInicialEnCuotasLogic.alDescontar(saldoInicial: saldo.amount, centavos: pendiente?.centavos ?? 0)
        if descontado.devueltas != SaldoInicialEnCuotasLogic.Descontado(saldo.metaRef)?.devueltas {
            // Aprende de los que sobran que algo se devolvió: otra vez en una fila nueva, o el otro teléfono podría pisarlo.
            _ = rehacer(saldo, amount: amount, lista: pendiente?.descontado ?? descontado, context: context)
            return true
        }
        guard let pendiente else { return !sobran.isEmpty }
        saldo.amount = amount
        saldo.metaRef = pendiente.descontado.texto
        saldo.recalculatePreferredCurrency(context: context)
        return true
    }

    /// El saldo inicial que cuenta y lo que tiene descontado.
    private static func elegido(
        _ saldos: [TransactionItem]
    ) -> (saldo: TransactionItem, descontado: SaldoInicialEnCuotasLogic.Descontado)? {
        guard let primero = saldos.first else { return nil }
        let listas = saldos.map { SaldoInicialEnCuotasLogic.Descontado($0.metaRef) }
        if saldos.count == 1 { return listas[0].map { (primero, $0) } }
        guard saldos.allSatisfy({ $0.currencyCode == primero.currencyCode }),
              let fundido = SaldoInicialEnCuotasLogic.fundir(listas, creados: saldos.map(\.createdAt)) else { return nil }
        return (saldos[fundido.posicion], fundido.descontado)
    }

    /// Reemplaza la fila del saldo inicial por otra igual con `amount` y `lista`. Sin guardar.
    private static func rehacer(_ saldo: TransactionItem, amount: Double,
                                lista: SaldoInicialEnCuotasLogic.Descontado, context: ModelContext) -> TransactionItem {
        let nuevo = TransactionItem(
            date: saldo.date, amount: amount, currencyCode: saldo.currencyCode, note: saldo.note,
            amountInPreferredCurrency: amount, preferredCurrencyCode: saldo.currencyCode,
            // Marcador: `recalculatePreferredCurrency`, justo abajo, convierte y decide la calidad de verdad.
            isExchangeRateProvisional: true)
        if amount == saldo.amount {
            // El mismo importe ya convertido, quizá con una tasa escrita a mano: se conserva.
            nuevo.amountInPreferredCurrency = saldo.amountInPreferredCurrency
            nuevo.preferredCurrencyCode = saldo.preferredCurrencyCode
            nuevo.exchangeRate = saldo.exchangeRate
            nuevo.isExchangeRateProvisional = saldo.isExchangeRateProvisional
        }
        nuevo.account = saldo.account
        nuevo.subcategory = saldo.subcategory
        nuevo.category = saldo.category
        nuevo.needOverride = saldo.needOverride
        nuevo.setTags(from: saldo.tags ?? [])
        nuevo.balanceAdjustmentType = SaldoInicialEnCuotasLogic.tipoSaldoInicial
        // La tarjeta sigue apuntada desde el mismo día: el estado de cuenta lo mira (`CreditCardStatementLogic`).
        nuevo.createdAt = saldo.createdAt
        nuevo.metaRef = conVersionNueva(lista).texto
        let conserva = amount == saldo.amount
        context.delete(saldo)
        context.insert(nuevo)
        if !conserva { nuevo.recalculatePreferredCurrency(context: context) }
        return nuevo
    }

    nonisolated private static func conVersionNueva(
        _ lista: SaldoInicialEnCuotasLogic.Descontado
    ) -> SaldoInicialEnCuotasLogic.Descontado {
        var lista = lista
        // Nunca por debajo de la que sustituye, aunque la hora del teléfono haya vuelto atrás.
        lista.version = max(ahora(), lista.version + 1)
        lista.desempate = Int64.random(in: 1...Int64(Int32.max))
        return lista
    }

    nonisolated private static func ahora() -> Int64 { Int64(Date.now.timeIntervalSince1970 * 1_000) }

    /// Lo que se anota en un saldo inicial que la persona acaba de escribir (`InitialBalanceService.setInitialBalance`), que
    /// ya es una fila nueva en lugar de `anteriores`. Tiene descontadas las partes que hay ahora, y ninguna más: lo escrito
    /// es lo que queda contando con ellas. `nil` en lo que no es una tarjeta con saldo inicial o cuotas: no hay nada que
    /// otro teléfono pueda pasar a la vez.
    nonisolated static func anotacionAlEditar(_ account: Account, anteriores: [TransactionItem]) -> String? {
        let suyas = partes(de: account)
        guard CompraEnCuotasService.esTarjeta(account) || !suyas.isEmpty, !anteriores.isEmpty || !suyas.isEmpty
        else { return nil }
        let listas = anteriores.compactMap { SaldoInicialEnCuotasLogic.Descontado($0.metaRef) }
        var lista = SaldoInicialEnCuotasLogic.Descontado()
        for parte in suyas {
            let (clave, centavos) = identidad(de: parte, en: account)
            lista.partes[clave] = centavos
        }
        for anterior in listas { lista.devueltas.formUnion(anterior.devueltas) }
        lista.edicion = max(ahora(), (listas.map(\.edicion).max() ?? 0) + 1)
        lista.version = listas.map(\.version).max() ?? 0
        return conVersionNueva(lista).texto
    }

    /// Un saldo inicial de tarjeta cuyo importe se cambió desde su ficha de registro: se reemplaza por otra fila, como al
    /// editarlo desde la cuenta. Devuelve la que queda. Sin guardar.
    static func reemplazarAlEditar(_ saldo: TransactionItem, context: ModelContext) -> TransactionItem {
        guard saldo.balanceAdjustmentType == SaldoInicialEnCuotasLogic.tipoSaldoInicial, let account = saldo.account,
              let lista = SaldoInicialEnCuotasLogic.Descontado(anotacionAlEditar(account, anteriores: [saldo]))
        else { return saldo }
        return rehacer(saldo, amount: saldo.amount, lista: lista, context: context)
    }

    /// La clave de una parte y cuánto salió del saldo inicial de `account`. Una parte de antes, o traída de otra cuenta, no
    /// lo dice: vale su importe, que es lo que el saldo inicial ya no tiene.
    nonisolated private static func identidad(de parte: TransactionItem, en account: Account) -> (clave: String, centavos: Int64) {
        let importe = CuotasCalculo.cents(abs(parte.amount))
        guard let marca = SaldoInicialEnCuotasLogic.Marca(parte.metaRef) else {
            return (SaldoInicialEnCuotasLogic.claveAntigua(creada: parte.createdAt), importe)
        }
        return (marca.clave, marca.cuenta == account.shortcutID ? marca.centavos : importe)
    }

    /// Lo que el saldo inicial tiene descontado ahora mismo, con las partes de antes incluidas: si otro teléfono las cambia
    /// a la vez, se sabe por cuánto estaban. Una parte de esta cuenta que siga sin descontar no se da por descontada.
    private static func descontado(de saldo: TransactionItem?,
                                   en account: Account) -> SaldoInicialEnCuotasLogic.Descontado {
        let guardada = SaldoInicialEnCuotasLogic.Descontado(saldo?.metaRef)
        var lista = guardada ?? SaldoInicialEnCuotasLogic.Descontado()
        for parte in partes(de: account) {
            let esDeAqui = SaldoInicialEnCuotasLogic.Marca(parte.metaRef)?.cuenta == account.shortcutID
            guard guardada == nil || !esDeAqui else { continue }
            let (clave, centavos) = identidad(de: parte, en: account)
            lista.partes[clave] = centavos
        }
        return lista
    }

    // MARK: - Escribir

    /// Pasa `monto` del saldo inicial a una parte en cuotas nueva. Devuelve la parte, o `nil` si no se pudo guardar.
    @discardableResult
    static func pasar(de saldoInicial: TransactionItem, monto: Double, cuotas: Int, proximaCuota: Date,
                      context: ModelContext, calendar: Calendar = .current) -> TransactionItem? {
        guard completarPendientes(de: saldoInicial.account, context: context) else { return nil }
        let disponible = SaldoInicialEnCuotasLogic.disponible(saldoInicial: saldoInicial.amount)
        guard SaldoInicialEnCuotasLogic.problema(monto: monto, cuotas: cuotas, disponible: disponible) == nil,
              let account = saldoInicial.account
        else { return nil }
        let reparto = SaldoInicialEnCuotasLogic.reparto(saldoInicial: saldoInicial.amount, monto: monto)
        var lista = descontado(de: saldoInicial, en: account)
        let marca = SaldoInicialEnCuotasLogic.Marca(cuenta: account.shortcutID,
                                                    clave: SaldoInicialEnCuotasLogic.claveNueva(),
                                                    centavos: CuotasCalculo.cents(abs(reparto.parte)))
        lista.partes[marca.clave] = marca.centavos
        let parte = TransactionItem(
            date: saldoInicial.date,
            amount: reparto.parte,
            currencyCode: saldoInicial.currencyCode,
            note: SaldoInicialCuotasText.nota,
            amountInPreferredCurrency: reparto.parte,
            preferredCurrencyCode: saldoInicial.currencyCode,
            // Marcador: `recalculatePreferredCurrency`, justo abajo, convierte y decide la calidad de verdad.
            isExchangeRateProvisional: true
        )
        parte.account = account
        parte.subcategory = saldoInicial.subcategory
        parte.category = saldoInicial.category
        parte.balanceAdjustmentType = SaldoInicialEnCuotasLogic.tipoParte
        parte.metaRef = marca.texto
        escribirCuotas(parte, cuotas: cuotas, proximaCuota: proximaCuota, calendar: calendar)
        context.insert(parte)
        parte.recalculatePreferredCurrency(context: context)
        saldoInicial.amount = reparto.saldoInicial
        saldoInicial.metaRef = lista.texto
        saldoInicial.recalculatePreferredCurrency(context: context)
        return guardar(context) ? parte : nil
    }

    /// Cambia el monto, las cuotas o la próxima cuota de una parte. La diferencia vuelve al saldo inicial (o sale de él).
    @discardableResult
    static func cambiar(_ parte: TransactionItem, monto: Double, cuotas: Int, proximaCuota: Date,
                        context: ModelContext, calendar: Calendar = .current) -> Bool {
        guard completarPendientes(de: parte.account, context: context) else { return false }
        let saldoInicial = saldoInicial(de: parte.account)
        let disponible = SaldoInicialEnCuotasLogic.disponible(saldoInicial: saldoInicial?.amount ?? 0,
                                                             parteActual: parte.amount)
        guard SaldoInicialEnCuotasLogic.problema(monto: monto, cuotas: cuotas, disponible: disponible) == nil
        else { return false }
        let reparto = SaldoInicialEnCuotasLogic.reparto(saldoInicial: saldoInicial?.amount ?? 0,
                                                        parteActual: parte.amount, monto: monto)
        // La lista se escribe solo junto con el importe del saldo inicial: por separado, otro teléfono podría quedarse con
        // la lista de uno y el importe del otro.
        var lista: SaldoInicialEnCuotasLogic.Descontado?
        if parte.amount != reparto.parte {
            if let account = parte.account {
                let (clave, salio) = identidad(de: parte, en: account)
                let sube = CuotasCalculo.cents(abs(reparto.parte)) - CuotasCalculo.cents(abs(parte.amount))
                lista = descontado(de: saldoInicial, en: account)
                lista?.partes[clave, default: 0] += sube
                parte.metaRef = SaldoInicialEnCuotasLogic.Marca(cuenta: account.shortcutID, clave: clave,
                                                                centavos: salio + sube).texto
            }
            parte.amount = reparto.parte
            parte.recalculatePreferredCurrency(context: context)
        }
        escribirCuotas(parte, cuotas: cuotas, proximaCuota: proximaCuota, calendar: calendar)
        if let saldoInicial, saldoInicial.amount != reparto.saldoInicial {
            saldoInicial.amount = reparto.saldoInicial
            if let lista { saldoInicial.metaRef = lista.texto }
            saldoInicial.recalculatePreferredCurrency(context: context)
        } else if saldoInicial == nil, reparto.saldoInicial != 0, let account = parte.account {
            // El saldo inicial se borró: lo que sale de la parte vuelve a uno nuevo, o lo que debes cambiaría.
            guard let sub = parte.subcategory
                    ?? InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context)
            else {
                context.rollback()
                return false
            }
            // Anota las partes que hay, con el importe nuevo de esta ya escrito.
            _ = InitialBalanceService.setInitialBalance(
                amount: reparto.saldoInicial, for: account, subcategory: sub,
                allTransactions: account.transactions ?? [], context: context)
        }
        return guardar(context)
    }

    /// Devuelve la parte entera al saldo inicial y la borra. El saldo inicial pasa a otra fila que recuerda que esa parte
    /// volvió: si otro teléfono, sin conexión, pasa otra y guarda el último, la devuelta no se pierde de la deuda. Si el saldo inicial ya no existe, la parte pasa a serlo.
    @discardableResult
    static func devolver(_ parte: TransactionItem, context: ModelContext) -> Bool {
        guard completarPendientes(de: parte.account, context: context) else { return false }
        if let saldoInicial = saldoInicial(de: parte.account) {
            let amount = SaldoInicialEnCuotasLogic.alDevolver(saldoInicial: saldoInicial.amount, parte: parte.amount)
            if let account = parte.account {
                var lista = descontado(de: saldoInicial, en: account)
                let clave = identidad(de: parte, en: account).clave
                lista.partes[clave] = nil
                lista.devueltas.insert(clave)
                _ = rehacer(saldoInicial, amount: amount, lista: lista, context: context)
            }
            context.delete(parte)
        } else {
            parte.installmentCount = nil
            parte.installmentAnnualRate = nil
            parte.installmentFirstDueDate = nil
            parte.balanceAdjustmentType = SaldoInicialEnCuotasLogic.tipoSaldoInicial
            parte.note = L10n.Account.initialBalanceNote
            parte.metaRef = nil
        }
        return guardar(context)
    }

    /// Las partes comparten la fecha del saldo inicial: cuando este se mueve (otro primer movimiento, una importación de
    /// registros más viejos), se mueven con él. Sin guardar: lo hace quien movió el saldo inicial.
    nonisolated static func alinearFechas(de account: Account, a fecha: Date, en transacciones: [TransactionItem],
                                          recalcular: (TransactionItem) -> Void) {
        let id = account.persistentModelID
        for parte in transacciones where parte.account?.persistentModelID == id && !parte.isDeleted && esParte(parte)
            && parte.date != fecha {
            parte.date = fecha
            recalcular(parte)
        }
    }

    // MARK: - Privado

    private static func escribirCuotas(_ parte: TransactionItem, cuotas: Int, proximaCuota: Date, calendar: Calendar) {
        parte.installmentCount = cuotas
        parte.installmentAnnualRate = nil
        parte.installmentFirstDueDate = calendar.startOfDay(for: proximaCuota)
    }

    private static func guardar(_ context: ModelContext) -> Bool {
        do {
            try context.save()
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
            CreditCardReminderScheduler.shared.requestReplan()
            return true
        } catch {
            #if DEBUG
            print("SaldoInicialEnCuotasService: Error: \(error)")
            #endif
            context.rollback()
            return false
        }
    }
}
