//
//  PrestamosEnFlujo.swift
//  Yala
//
//  Préstamos con personas (2.4), criterio 7: el Flujo de caja enseña lo que falta devolver de un préstamo en su fecha
//  acordada y deja de enseñarlo al saldarse. «Le presté» es dinero que entra; «Me prestó», dinero que sale. Cada préstamo
//  es una fila («Diego te devuelve»). Sin fecha acordada va al final del mes en curso, en gris y sin sumar; una fecha de un
//  mes ya cerrado no se proyecta: el préstamo sigue en «por cobrar», pero ese mes no espera nada.
//
//  EL SALDO (YAL-126). Al prestar, el puente saca el dinero de tu cuenta y lo deja en la cuenta de Grupos («por cobrar»).
//  Si esa cuenta suma en el saldo («Incluir grupos en saldo total»), la devolución solo cambia el dinero de sitio: sumarla
//  al «Al 30 tendrías» contaría lo mismo dos veces. Por eso cada fila dice si el saldo ya la cuenta (`yaEnElSaldo`).
//
//  CON FECHA POR DELANTE (YAL-698). Un préstamo o un abono que apuntaste para más adelante mueve el saldo del día en que
//  cae (`fechados`), sin ser ingreso ni gasto, y desde ahí cuenta como hecho: el préstamo espera su devolución y el abono la
//  salda. Solo si su dinero ya está anotado en una cuenta tuya; si espera en la Bandeja, no se proyecta nada de él.
//

import Foundation
import SwiftData

@MainActor
enum PrestamosEnFlujo {

    /// Lo que un préstamo abierto mueve en el flujo de caja, en la divisa del plan.
    nonisolated struct Fila: Equatable, Sendable, Identifiable {
        let id: UUID
        let persona: String
        let sentido: PrestamosLogic.Sentido
        /// Lo que falta, siempre positivo: el lado lo dice `sentido`.
        let importe: Double
        /// El día en que se espera, que decide su mes: el acordado; mañana, si es hoy o ya pasó (como un pago
        /// planificado); sin fecha, el último del mes en curso.
        let dia: Date
        /// `nil`: sin fecha, en gris y fuera de los totales.
        let fechaAcordada: Date?
        /// Convertido desde otra divisa con una tasa que no es la del día.
        let esAproximado: Bool
        /// El saldo ya cuenta lo prestado en la cuenta de Grupos: la devolución no lo mueve.
        let yaEnElSaldo: Bool

        /// Suma en los totales del mes.
        var cuenta: Bool { fechaAcordada != nil }
        var entra: Double { sentido == .lePreste ? importe : 0 }
        var sale: Double { sentido == .mePresto ? importe : 0 }
    }

    /// Las filas de las líneas del flujo de cada préstamo (`PrestamosLogic.lineasFlujo`), del inicio del mes de `ahora` a
    /// `hasta` (incluido), por día y con lo sin fecha al final. Puro.
    static func filas(
        _ lineas: [PrestamosLogic.LineaFlujo], divisa: String, converter: any CurrencyConverting,
        ahora: Date, hasta: Date, enElSaldo: Set<UUID>, calendar: Calendar
    ) -> [Fila] {
        guard let desde = calendar.dateInterval(of: .month, for: ahora)?.start else { return [] }
        let filas: [Fila] = lineas.compactMap { linea in
            guard linea.fecha >= desde, linea.fecha <= hasta else { return nil }
            let dia: Date
            if linea.sinFecha {
                dia = calendar.startOfDay(for: linea.fecha)
            } else {
                guard let dibujo = ProjectedFlowCalculator.drawingDay(
                    forOccurrence: linea.fecha, today: ahora, calendar: calendar), dibujo <= hasta else { return nil }
                dia = dibujo
            }
            let enSuDivisa = PrestamosLogic.monto(abs(linea.centimos))
            let importe = linea.divisa == divisa ? enSuDivisa : NSDecimalNumber(
                decimal: converter.convert(Decimal(enSuDivisa), from: linea.divisa, to: divisa, on: linea.fecha)
            ).doubleValue
            return Fila(
                id: linea.id, persona: linea.persona, sentido: linea.sentido, importe: importe, dia: dia,
                fechaAcordada: linea.sinFecha ? nil : linea.fecha, esAproximado: linea.divisa != divisa,
                yaEnElSaldo: enElSaldo.contains(linea.id))
        }
        return filas.sorted {
            ($0.cuenta ? 0 : 1, $0.dia, $0.id.uuidString) < ($1.cuenta ? 0 : 1, $1.dia, $1.id.uuidString)
        }
    }

    /// Lee los préstamos del almacén (solo los grupos que tienen alguno) y devuelve sus filas, del inicio del mes en curso
    /// al último instante de `ultimoMes`. `cuentasDelSaldo`: las cuentas que suma el saldo de quien llama. Un préstamo o un
    /// abono fechado por delante cuenta si `fechados` proyecta su registro; si no, aún no pasó: ni se espera su devolución
    /// ni salda nada.
    static func filas(
        context: ModelContext?, divisa: String, converter: any CurrencyConverting,
        ahora: Date, ultimoMes: Date, cuentasDelSaldo: EntityFilter<PersistentIdentifier>, calendar: Calendar
    ) -> [Fila] {
        guard let context, let fin = calendar.dateInterval(of: .month, for: ultimoMes)?.end else { return [] }
        do {
            let marcados = try context.fetch(FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.isLoan }))
                .filter { !$0.isDeleted }
            guard !marcados.isEmpty else { return [] }
            let mañana = LiveBalanceCalculator.TodayCutoff(asOf: ahora, calendar: calendar).startOfTomorrow
            var lineas: [PrestamosLogic.LineaFlujo] = []
            for zona in Set(marcados.map(\.groupZoneID)) {
                let delGrupo = try context.fetch(FetchDescriptor<SplitSettlement>(
                    predicate: #Predicate { $0.groupZoneID == zona }))
                let miembros = try context.fetch(FetchDescriptor<SplitMember>(
                    predicate: #Predicate { $0.groupZoneID == zona }, sortBy: [SortDescriptor(\.joinedAt)]))
                // Vistos desde el usuario (identidad resuelta), con la fecha acordada: el sentido y la fecha deciden
                // si es entrada o salida y en qué día cae.
                guard let yo = GroupExpenseService.resolveCurrentUserMember(from: miembros) else { continue }
                // El grupo es de dos: todas las filas que no son tuyas son la misma persona, como en su ficha y en el
                // recordatorio.
                let otros = miembros.filter { $0.id != yo.id }
                let pagos = PrestamosFichaDatos.pagos(
                    settlements: delGrupo, myMemberID: yo.id.uuidString,
                    personMemberIDs: Set(otros.map { $0.id.uuidString }))
                // Un pago por delante que cubre más que el préstamo sí se proyecta como movimiento fechado: ése ya salda.
                let sinProyectar = PrestamosEnEstadisticas.pagosDePrestamo(pagos)
                let porDelante = try registrosPorDelante(pagos, mañana: mañana, context: context)
                let cuentan = pagos.filter {
                    $0.fecha < mañana || !sinProyectar.contains($0.id) || porDelante[$0.id] != nil
                }
                // Lo que aún no prestaste y no tiene fecha de regreso no se enseña como algo que te deben este mes.
                let prestamos = PrestamosLogic.prestamos(cuentan)
                    .filter { $0.fecha < mañana || $0.fechaAcordada != nil }
                let salida = Dictionary(prestamos.map { ($0.id, $0.fecha) }, uniquingKeysWith: max)
                lineas += PrestamosLogic.lineasFlujo(
                    persona: otros.first?.displayName ?? "", prestamos: prestamos, ahora: ahora, calendar: calendar
                ).map { linea in
                    // Un préstamo por delante no vuelve antes de salir: si su regreso quedó puesto antes, se espera el día
                    // en que lo prestas.
                    guard !linea.sinFecha, let sale = salida[linea.id], sale >= mañana, linea.fecha < sale else {
                        return linea
                    }
                    return PrestamosLogic.LineaFlujo(
                        id: linea.id, persona: linea.persona, sentido: linea.sentido, centimos: linea.centimos,
                        divisa: linea.divisa, fecha: sale, sinFecha: false)
                }
            }
            return filas(
                lineas, divisa: divisa, converter: converter, ahora: ahora, hasta: fin.addingTimeInterval(-1),
                enElSaldo: try enElSaldo(lineas.map(\.id), cuentas: cuentasDelSaldo, context: context),
                calendar: calendar)
        } catch {
            #if DEBUG
            print("PrestamosEnFlujo: Error fetching settlements: \(error)")
            #endif
            return []
        }
    }

    // MARK: - Con fecha por delante

    /// Lo que un préstamo o un abono con fecha por delante mueve en el saldo, en la divisa del plan.
    nonisolated struct Fechado: Equatable, Sendable {
        let dia: Date
        /// Con el signo del saldo: positivo si entra.
        let importe: Double
        let esAproximado: Bool
        /// Una cuota de una venta «Me están devolviendo»: la partida del mes la nombra aparte.
        var esVenta = false
        /// Una devolución de un gasto tuyo (`DevolucionesEnFlujo`): también con su nombre en la partida.
        var esDevolucion = false
    }

    /// Los préstamos y abonos con fecha de mañana a `hasta` (incluido) que mueven el saldo, uno por pago y día. Es la ÚNICA
    /// pieza que los proyecta, para los dos motores: el flujo de caja (`CashFlowProjectionCalculator`) y «Ver proyectado»
    /// (`ProjectedFlowBuilder`). Suma los registros de cada pago que viven en una cuenta del saldo; con los grupos dentro,
    /// el de tu cuenta y el de la cuenta de Grupos se anulan y no sale nada. `cuenta` acota además los registros (filtros).
    static func fechados(
        context: ModelContext?, divisa: String, converter: any CurrencyConverting, ahora: Date, hasta: Date,
        cuentasDelSaldo: EntityFilter<PersistentIdentifier>, calendar: Calendar,
        cuenta: (TransactionItem) -> Bool = { _ in true }
    ) -> [Fechado] {
        guard let context else { return [] }
        do {
            let marcados = try context.fetch(FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.isLoan }))
                .filter { !$0.isDeleted }
            guard !marcados.isEmpty else { return [] }
            let mañana = LiveBalanceCalculator.TodayCutoff(asOf: ahora, calendar: calendar).startOfTomorrow
            var resultado: [Fechado] = []
            for zona in Set(marcados.map(\.groupZoneID)) {
                let delGrupo = try context.fetch(FetchDescriptor<SplitSettlement>(
                    predicate: #Predicate { $0.groupZoneID == zona }))
                let porPago = try registrosPorDelante(
                    PrestamosEnEstadisticas.pagos(de: delGrupo), mañana: mañana, context: context)
                for registros in porPago.values {
                    var porDia: [Date: (importe: Double, aproximado: Bool)] = [:]
                    for tx in registros where tx.date >= mañana && tx.date <= hasta {
                        guard let suCuenta = tx.account, suCuenta.sumsInBalance,
                              cuentasDelSaldo.matches(suCuenta.persistentModelID), cuenta(tx) else { continue }
                        let entero = CashFlowCalculator.resolvedAmount(
                            tx, currencyCode: divisa, adjustment: .none, converter: converter)
                        let dia = calendar.startOfDay(for: tx.date)
                        let previo = porDia[dia] ?? (0, false)
                        porDia[dia] = (previo.importe + entero.value,
                                       previo.aproximado || entero.approximateMagnitude > 0 || tx.currencyCode != divisa)
                    }
                    for (dia, suma) in porDia where abs(suma.importe) >= 0.005 {
                        resultado.append(Fechado(dia: dia, importe: suma.importe, esAproximado: suma.aproximado))
                    }
                }
            }
            return resultado.sorted { ($0.dia, $0.importe) < ($1.dia, $1.importe) }
        } catch {
            #if DEBUG
            print("PrestamosEnFlujo: Error fetching dated loans: \(error)")
            #endif
            return []
        }
    }

    /// Los préstamos y abonos enteros con fecha de mañana en adelante cuyo dinero ya está anotado en una cuenta tuya, con
    /// todos sus registros: los que llevan el pago y el que aprobaste desde la Bandeja. Sin el de tu cuenta no entra: el de
    /// Grupos solo, por su lado, movería el saldo a medias.
    private static func registrosPorDelante(
        _ pagos: [PrestamosLogic.Pago], mañana: Date, context: ModelContext
    ) throws -> [UUID: [TransactionItem]] {
        let porDelante = pagos.filter { $0.fecha >= mañana }
        guard !porDelante.isEmpty else { return [:] }
        let dePrestamo = PrestamosEnEstadisticas.pagosDePrestamo(pagos)
        let aprobado = DraftStatus.approved.rawValue
        var resultado: [UUID: [TransactionItem]] = [:]
        for pago in porDelante where dePrestamo.contains(pago.id) {
            let clave: String? = pago.id.uuidString
            var registros = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitSettlementID == clave }))
            let marcas = try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate {
                $0.splitSettlementID == clave && $0.statusRaw == aprobado
            }))
            for tx in marcas.compactMap(\.approvedTransaction)
            where !registros.contains(where: { $0.persistentModelID == tx.persistentModelID }) {
                registros.append(tx)
            }
            registros.removeAll { $0.isDeleted || $0.balanceAdjustmentType != nil }
            let enTuCuenta = registros.contains { tx in
                guard let cuenta = tx.account else { return false }
                return !cuenta.isSystemAccount
            }
            if enTuCuenta { resultado[pago.id] = registros }
        }
        return resultado
    }

    /// Los préstamos cuyo registro en la cuenta de Grupos vive en una cuenta que suma. Por la cuenta y no por la lista de
    /// movimientos: la de Tendencias quita los registros de grupo con su interruptor, y su saldo de partida no.
    private static func enElSaldo(
        _ prestamos: [UUID], cuentas: EntityFilter<PersistentIdentifier>, context: ModelContext
    ) throws -> Set<UUID> {
        var dentro: Set<UUID> = []
        for id in prestamos {
            let clave: String? = id.uuidString
            let registros = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitSettlementID == clave }))
            let suma = registros.contains { registro in
                guard !registro.isDeleted, let cuenta = registro.account, cuenta.isSystemAccount else { return false }
                return cuenta.sumsInBalance && cuentas.matches(cuenta.persistentModelID)
            }
            if suma { dentro.insert(id) }
        }
        return dentro
    }
}
