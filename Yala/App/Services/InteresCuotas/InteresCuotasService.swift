//
//  InteresCuotasService.swift
//  Yala
//
//  Apunta solo el interés de cada cuota de una compra con intereses (card YAL-400): un gasto de la tarjeta el día del
//  corte, con la categoría de la compra y la nota «Interés · Laptop, cuota 3 de 12». La cuenta es de
//  `InteresCuotasLogic`; aquí se lee SwiftData y se escribe.
//
//  Corre al guardar unas cuotas (`CompraEnCuotasService`) y en cada arranque y vuelta a primer plano
//  (`AppBootstrapper.processDueScheduledPayments`, que ya espera a que el almacén esté al día). Es idempotente: si nada
//  cambió, no escribe ni guarda.
//
//  Solo toca intereses cuya compra está en este teléfono. Una compra borrada deja sus intereses (son cargos que el banco
//  ya cobró), y un teléfono al que todavía no llegó la compra no borra nada.
//

import Foundation
import SwiftData

@MainActor
enum InteresCuotasService {

    struct Resultado: Equatable {
        var creados = 0
        var actualizados = 0
        var borrados = 0
        var cambio: Bool { creados + actualizados + borrados > 0 }
    }

    /// Pone al día los intereses de todas las compras en cuotas. `avisa` refresca los widgets y las pantallas al guardar
    /// algo: lo pide quien corre solo (el arranque); quien acaba de guardar unas cuotas ya avisa él. `recienGuardada` es la
    /// compra cuyas cuotas se acaban de guardar o quitar: es la dueña de sus intereses aunque otros gastos compartan su
    /// instante de creación (una compra antigua, de antes de que existiera ese campo).
    @discardableResult
    static func reconciliar(context: ModelContext, hoy: Date = .now, calendar: Calendar = .current,
                            avisa: Bool = true, recienGuardada: TransactionItem? = nil) -> Resultado {
        var resultado = Resultado()
        do {
            let intereses = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.metaRef != nil }))
                .compactMap { item -> (item: TransactionItem, ref: InteresCuotasLogic.Ref)? in
                    InteresCuotasLogic.leer(item.metaRef).map { (item, $0) }
                }
            let enCuotas = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.installmentCount != nil }))
                .filter { !InteresCuotasLogic.esInteres($0.metaRef) }

            // Qué compras se reconcilian. Una compra se reconoce por su instante de creación, y dos compras con cuotas en
            // el mismo milisegundo (una importación) no se pueden distinguir: esas no se tocan.
            let enCuotasPorMs = Dictionary(grouping: enCuotas) { InteresCuotasLogic.milisegundos($0.createdAt) }
            func conCuotasCerca(_ ms: Int64) -> [TransactionItem] {
                (enCuotasPorMs[ms - 1] ?? []) + (enCuotasPorMs[ms] ?? []) + (enCuotasPorMs[ms + 1] ?? [])
            }
            var compras: [TransactionItem] = []
            var vistas = Set<PersistentIdentifier>()
            let msConIntereses = Set(intereses.map(\.ref.compraMs))
            for compra in enCuotas {
                let ms = InteresCuotasLogic.milisegundos(compra.createdAt)
                let tieneApuntes = (ms - 1...ms + 1).contains { msConIntereses.contains($0) }
                guard (compra.installmentAnnualRate ?? 0) > 0 || tieneApuntes else { continue }
                guard conCuotasCerca(ms).count == 1 else {
                    #if DEBUG
                    print("InteresCuotasService: compras con el mismo instante; no se reconcilian")
                    #endif
                    continue
                }
                compras.append(compra)
                vistas.insert(compra.persistentModelID)
            }
            // Intereses de una compra que ya no tiene cuotas (se quitaron): su compra es el único gasto de ese instante.
            // Si hay más de uno, o ninguno (aún no llegó, o se borró), no se toca nada.
            for ms in msConIntereses where conCuotasCerca(ms).isEmpty {
                let compra: TransactionItem
                if let recienGuardada, !InteresCuotasLogic.esInteres(recienGuardada.metaRef),
                   InteresCuotasLogic.esDeLaCompra(InteresCuotasLogic.Ref(compraMs: ms, cuota: 1),
                                                   creada: recienGuardada.createdAt) {
                    compra = recienGuardada
                } else {
                    let candidatas = try comprasCreadas(en: ms, context: context)
                    guard candidatas.count == 1, let unica = candidatas.first else { continue }
                    compra = unica
                }
                guard !vistas.contains(compra.persistentModelID) else { continue }
                compras.append(compra)
                vistas.insert(compra.persistentModelID)
            }
            guard !compras.isEmpty else { return resultado }

            let cuentas = try context.fetch(FetchDescriptor<Account>())
            let roles = cuentas.lineRoles
            let porID = Dictionary(cuentas.map { ($0.shortcutID, $0) }, uniquingKeysWith: { a, _ in a })
            func principal(de cuenta: Account) -> Account {
                if case .line(let principalID)? = roles[cuenta.shortcutID], let cabeza = porID[principalID] {
                    return cabeza
                }
                return cuenta
            }

            for compra in compras {
                guard !RecordPendingDeletion.shared.hides(compra.persistentModelID,
                                                          transferPairID: compra.transferPairID),
                      let plan = plan(de: compra, principal: principal(de:), calendar: calendar)
                else { continue }
                let suyos = intereses.filter { InteresCuotasLogic.esDeLaCompra($0.ref, creada: compra.createdAt) }
                let existentes = suyos.enumerated().map { indice, par in
                    InteresCuotasLogic.Existente(indice: indice, cuota: par.ref.cuota, fecha: par.item.date,
                                                 monto: abs(par.item.amount), creado: par.item.createdAt)
                }
                var borrados = Set<Int>()
                var cambiados = Set<Int>()
                for accion in InteresCuotasLogic.reconciliar(plan: plan, hoy: hoy, existentes: existentes,
                                                             calendar: calendar) {
                    switch accion {
                    case .crear(let apunte):
                        crear(apunte, de: compra, context: context)
                        resultado.creados += 1
                    case .actualizar(let indice, let apunte):
                        let item = suyos[indice].item
                        item.date = apunte.fecha
                        item.amount = -abs(apunte.monto)
                        cambiados.insert(indice)
                    case .borrar(let indice):
                        context.delete(suyos[indice].item)
                        borrados.insert(indice)
                        resultado.borrados += 1
                    }
                }
                // La compra cambió de tarjeta (o de línea): sus intereses se van con ella.
                for (indice, par) in suyos.enumerated() where !borrados.contains(indice) {
                    guard let cuenta = compra.account else { continue }
                    if par.item.account?.persistentModelID != cuenta.persistentModelID
                        || par.item.currencyCode != compra.currencyCode {
                        par.item.account = cuenta
                        par.item.currencyCode = compra.currencyCode
                        cambiados.insert(indice)
                    }
                }
                for indice in cambiados {
                    suyos[indice].item.recalculatePreferredCurrency(context: context)
                }
                resultado.actualizados += cambiados.count
            }
            guard resultado.cambio else { return resultado }
            try context.save()
            if avisa {
                WidgetDataCache.updateCache(context: context)
                SessionState.shared.incrementDataVersion()
            }
        } catch {
            #if DEBUG
            print("InteresCuotasService: Error: \(error)")
            #endif
            context.rollback()
            return Resultado()
        }
        return resultado
    }

    /// El plan de intereses de una compra (`InteresCuotasLogic.todosLosApuntes`), o `nil` si con lo que hay en el teléfono
    /// no se puede saber: sin su tarjeta (la relación aún no llegó por iCloud) o con las cuotas a medias. «No sé» no es
    /// «ninguno»: con `nil` no se toca nada. Sin cuotas, sin TEA o en una cuenta que no es tarjeta, el plan está vacío y
    /// sus intereses se quitan. Los días de corte y de pago son los de la principal de la tarjeta.
    private static func plan(de compra: TransactionItem, principal: (Account) -> Account,
                             calendar: Calendar) -> [InteresCuotasLogic.Apunte]? {
        guard let cuenta = compra.account else { return nil }
        guard compra.installmentCount != nil else { return [] }
        guard compra.installmentFirstDueDate != nil else { return nil }
        guard CompraEnCuotasService.esTarjeta(cuenta),
              let terms = CreditCardReminderScheduler.installmentTerms(of: compra)
        else { return [] }
        let cabeza = principal(cuenta)
        return InteresCuotasLogic.todosLosApuntes(terms, statementDay: cabeza.creditCardStatementDay,
                                                  paymentDay: cabeza.creditCardPaymentDay, calendar: calendar)
    }

    /// Las compras creadas en ese milisegundo (±1), con o sin cuotas.
    private static func comprasCreadas(en ms: Int64, context: ModelContext) throws -> [TransactionItem] {
        let desde = Date(timeIntervalSince1970: Double(ms - 1) / 1_000)
        let hasta = Date(timeIntervalSince1970: Double(ms + 2) / 1_000)
        return try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.createdAt >= desde && $0.createdAt < hasta }))
            .filter { !InteresCuotasLogic.esInteres($0.metaRef) && $0.amount < 0 }
    }

    private static func crear(_ apunte: InteresCuotasLogic.Apunte, de compra: TransactionItem, context: ModelContext) {
        let item = TransactionItem(date: apunte.fecha, amount: -abs(apunte.monto), currencyCode: compra.currencyCode)
        let total = compra.installmentCount ?? apunte.cuota
        item.note = InteresCuotasText.nota(CuotasTitulo.titulo(of: compra), cuota: apunte.cuota, de: total)
        item.metaRef = InteresCuotasLogic.ref(compraCreada: compra.createdAt, cuota: apunte.cuota)
        // Por el alta directa: asignar la tarjeta y la categoría cargaba todos sus movimientos (YAL-785).
        AltaDeMovimiento.insertar(item, cuenta: compra.account, categoria: compra.category,
                                  subcategoria: compra.subcategory, en: context)
        item.recalculatePreferredCurrency(context: context)
    }
}
