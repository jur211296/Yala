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

import Foundation
import SwiftData

@MainActor
enum SaldoInicialEnCuotasService {

    static func esParte(_ item: TransactionItem) -> Bool {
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
    static func partes(de account: Account?) -> [TransactionItem] {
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
            var cambio = false
            for saldo in saldos where completar(saldo.account, context: context) { cambio = true }
            return cambio ? guardar(context) : false
        } catch {
            #if DEBUG
            print("SaldoInicialEnCuotasService: Error: \(error)")
            #endif
            return false
        }
    }

    /// Lo mismo, para una cuenta, antes de enseñar o cambiar sus cuotas. `false` solo si no se pudo guardar.
    @discardableResult
    static func completarPendientes(de account: Account?, context: ModelContext) -> Bool {
        completar(account, context: context) ? guardar(context) : true
    }

    /// Sin guardar. Con dos saldos iniciales en la cuenta (duplicados por limpiar), o con una divisa a medio cambiar, no se
    /// sabe de cuál descontar: no se toca nada.
    private static func completar(_ account: Account?, context: ModelContext) -> Bool {
        guard let account else { return false }
        let saldos = (account.transactions ?? []).filter {
            !$0.isDeleted && $0.balanceAdjustmentType == SaldoInicialEnCuotasLogic.tipoSaldoInicial
        }
        guard saldos.count == 1, let saldo = saldos.first,
              let descontado = SaldoInicialEnCuotasLogic.Descontado(saldo.metaRef)
        else { return false }
        let marcas = partes(de: account).filter { $0.currencyCode == saldo.currencyCode }
            .compactMap { SaldoInicialEnCuotasLogic.Marca($0.metaRef) }
            .filter { $0.cuenta == account.shortcutID }
        guard let pendiente = SaldoInicialEnCuotasLogic.pendiente(descontado: descontado, partes: marcas)
        else { return false }
        saldo.amount = SaldoInicialEnCuotasLogic.alDescontar(saldoInicial: saldo.amount, centavos: pendiente.centavos)
        saldo.metaRef = pendiente.descontado.texto
        saldo.recalculatePreferredCurrency(context: context)
        return true
    }

    /// La clave de una parte y cuánto salió del saldo inicial de `account`. Una parte de antes, o traída de otra cuenta, no
    /// lo dice: vale su importe, que es lo que el saldo inicial ya no tiene.
    private static func identidad(de parte: TransactionItem, en account: Account) -> (clave: String, centavos: Int64) {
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
            let nuevo = InitialBalanceService.setInitialBalance(
                amount: reparto.saldoInicial, for: account, subcategory: sub,
                allTransactions: account.transactions ?? [], context: context)
            if let lista { nuevo.metaRef = lista.texto }
        }
        return guardar(context)
    }

    /// Devuelve la parte entera al saldo inicial y la borra. Si el saldo inicial ya no existe, la parte pasa a serlo.
    @discardableResult
    static func devolver(_ parte: TransactionItem, context: ModelContext) -> Bool {
        guard completarPendientes(de: parte.account, context: context) else { return false }
        if let saldoInicial = saldoInicial(de: parte.account) {
            saldoInicial.amount = SaldoInicialEnCuotasLogic.alDevolver(saldoInicial: saldoInicial.amount,
                                                                       parte: parte.amount)
            if let account = parte.account {
                var lista = descontado(de: saldoInicial, en: account)
                lista.partes[identidad(de: parte, en: account).clave] = nil
                saldoInicial.metaRef = lista.texto
            }
            saldoInicial.recalculatePreferredCurrency(context: context)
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
    static func alinearFechas(de account: Account, a fecha: Date, en transacciones: [TransactionItem],
                              context: ModelContext) {
        let id = account.persistentModelID
        for parte in transacciones where parte.account?.persistentModelID == id && !parte.isDeleted && esParte(parte)
            && parte.date != fecha {
            parte.date = fecha
            parte.recalculatePreferredCurrency(context: context)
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
