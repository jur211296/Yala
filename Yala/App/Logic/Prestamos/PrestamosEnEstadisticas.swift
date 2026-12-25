//
//  PrestamosEnEstadisticas.swift
//  Yala
//
//  Préstamos con personas (2.4): un préstamo y su devolución mueven dinero entre cuentas, no son gasto ni ingreso.
//
//  El puente apunta cada pago de grupo como «Liquidación enviada» (gasto) en la cuenta real y su gemela «Pago de
//  liquidación» (ingreso) en «Grupos», y con el interruptor de Grupos encendido las dos entran en las estadísticas
//  (`BridgedTransactionFilter`). Para un pago de una deuda de grupo eso es lo de siempre; para un préstamo, no: prestar
//  S/ 500 subía el gasto del mes en S/ 500. Este tipo dice qué filas son de un préstamo, y `GroupBridgeStatsAdjustment`
//  las deja en cero y fuera de ingresos y gastos. El saldo no cambia: lo calculan `LiveBalanceCalculator` y compañía, que
//  no leen el ajuste.
//
//  Qué filas: las patas del préstamo, las de un pago que lo devuelve ENTERO (un abono que sobra no: lo que sobra paga
//  otra cosa) y el registro que la persona aprobó en la Bandeja para la entrada de ese dinero (la marca de aprobación
//  apunta a él; el registro no lleva `splitSettlementID`).
//

import Foundation
import OSLog
import SwiftData

@MainActor
enum PrestamosEnEstadisticas {

    /// Los pagos que son préstamo o abono entero, por grupo. Puro.
    nonisolated static func pagosDePrestamo(_ pagos: [PrestamosLogic.Pago]) -> Set<UUID> {
        let prestamos = PrestamosLogic.prestamos(pagos)
        guard !prestamos.isEmpty else { return [] }
        var aplicado: [UUID: Int] = [:]
        for prestamo in prestamos {
            for abono in prestamo.abonos { aplicado[abono.pagoID, default: 0] += abono.centimos }
        }
        var ids = Set(prestamos.map(\.id))
        for pago in pagos where !pago.esPrestamo {
            if let centimos = aplicado[pago.id], centimos == pago.montoCentimos { ids.insert(pago.id) }
        }
        return ids
    }

    /// Los pagos de un grupo vistos desde uno de sus dos lados (da igual cuál: el reparto solo mira sentidos opuestos).
    static func pagos(de settlements: [SplitSettlement]) -> [PrestamosLogic.Pago] {
        let vivos = settlements.filter { !$0.isDeleted && $0.isConfirmed }
        guard let ancla = vivos.first(where: \.isLoan)?.fromMemberID else { return [] }
        return vivos.compactMap { pago in
            guard pago.fromMemberID == ancla || pago.toMemberID == ancla else { return nil }
            return PrestamosLogic.Pago(
                id: pago.id, deMi: pago.fromMemberID == ancla, montoCentimos: PrestamosLogic.centimos(pago.amount),
                divisa: pago.currencyCode, fecha: pago.date, esPrestamo: pago.isLoan,
                fechaAcordada: nil, recordarme: false, nota: nil)
        }
    }

    /// Las filas de `transactions` que son de un préstamo, más los cobros de una venta en cuotas que cuenta como «Me
    /// están devolviendo» (Ventas en cuotas 2.4): suben la cuenta, pero no son ingreso.
    static func filas(de transactions: [TransactionItem], context: ModelContext) -> Set<PersistentIdentifier> {
        filasYVentas(de: transactions, context: context).todas
    }

    /// Lo mismo que `filas`, con las que se sabe que son de una venta también aparte. Las ventas se leen una sola vez: si la
    /// lectura falla, el fallo se anota una vez.
    static func filasYVentas(de transactions: [TransactionItem], context: ModelContext)
        -> (todas: Set<PersistentIdentifier>, ventas: Set<PersistentIdentifier>) {
        let (apartadas, ventas) = leerFilasDeVentas(de: transactions, context: context)
        return (filasDePrestamos(de: transactions, context: context).union(apartadas), ventas)
    }

    /// Los cobros (registros enlazados por `scheduledPaymentID`) que no cuentan como ingreso por una venta en modo
    /// devolución. Vacío, con una sola lectura, si no hay ninguna. Si las ventas no se dejan leer, ver «Cuando una lectura
    /// falla».
    static func filasDeVentasQueDevuelven(de transactions: [TransactionItem],
                                          context: ModelContext) -> Set<PersistentIdentifier> {
        leerFilasDeVentas(de: transactions, context: context).apartadas
    }

    /// `apartadas` no cuentan como ingreso; `ventas` son las que se sabe que son de una venta, y las únicas que el Flujo de
    /// caja llama «Lo que te devuelven de una venta». Solo difieren sin ninguna lectura buena: ahí se aparta todo cobro
    /// con enlace, y no se dice que sea de una venta (YAL-748).
    private static func leerFilasDeVentas(de transactions: [TransactionItem], context: ModelContext)
        -> (apartadas: Set<PersistentIdentifier>, ventas: Set<PersistentIdentifier>) {
        let devolucion: String? = VentaCuotasLogic.Modo.devolucion.rawValue
        let ids: Set<String>
        do {
            let ventas = try leer(.ventas, FetchDescriptor<ScheduledPayment>(predicate: #Predicate {
                $0.saleCountsAs == devolucion
            }), context: context)
            ids = Set(ventas.filter { !$0.isDeleted && $0.saleTotal != nil }.map(\.id.uuidString))
            recordar(context) { $0.ventas = ids }
        } catch {
            guard let ultimas = recuerdo(de: context)?.ventas else {
                anotarFallo(.ventas, error, respaldo: "sin-memoria")
                return (Set(transactions.filter { !$0.isDeleted && $0.amount > 0 && $0.scheduledPaymentID != nil }
                    .map(\.persistentModelID)), [])
            }
            anotarFallo(.ventas, error, respaldo: "ultima-lectura")
            ids = ultimas
        }
        guard !ids.isEmpty else { return ([], []) }
        var filas: Set<PersistentIdentifier> = []
        for tx in transactions where !tx.isDeleted {
            if let sid = tx.scheduledPaymentID, ids.contains(sid) { filas.insert(tx.persistentModelID) }
        }
        return (filas, filas)
    }

    private static func filasDePrestamos(de transactions: [TransactionItem],
                                         context: ModelContext) -> Set<PersistentIdentifier> {
        let pagosDePrestamo: Set<String>
        do {
            pagosDePrestamo = try leerPagosDePrestamo(context: context)
            recordar(context) { $0.prestamos = pagosDePrestamo }
        } catch {
            guard let ultimos = recuerdo(de: context)?.prestamos else {
                anotarFallo(.prestamos, error, respaldo: "sin-memoria")
                return Set(transactions.filter { pagoDeGrupo(de: $0) != nil }.map(\.persistentModelID))
            }
            anotarFallo(.prestamos, error, respaldo: "ultima-lectura")
            pagosDePrestamo = ultimos
        }
        guard !pagosDePrestamo.isEmpty else { return [] }

        var filas: Set<PersistentIdentifier> = []
        for tx in transactions {
            if let sid = tx.splitSettlementID, pagosDePrestamo.contains(sid) { filas.insert(tx.persistentModelID) }
        }
        // La entrada que la persona apuntó desde la Bandeja: la marca de aprobación lleva el pago y apunta al registro.
        let aprobado = DraftStatus.approved.rawValue
        do {
            for sid in pagosDePrestamo {
                let optionalSid: String? = sid
                let marcas = try leer(.marcas, FetchDescriptor<InboxDraft>(predicate: #Predicate {
                    $0.splitSettlementID == optionalSid && $0.statusRaw == aprobado
                }), context: context)
                for marca in marcas {
                    if let tx = marca.approvedTransaction { filas.insert(tx.persistentModelID) }
                }
            }
        } catch {
            // Las marcas también se alcanzan desde el registro, sin buscarlas: por ahí se llega a las mismas filas.
            anotarFallo(.marcas, error, respaldo: "desde-el-registro")
            for tx in transactions {
                if let sid = pagoDeGrupo(de: tx), pagosDePrestamo.contains(sid) { filas.insert(tx.persistentModelID) }
            }
        }
        return filas
    }

    /// Los pagos de préstamo de todos los grupos. Lanza si algún grupo no se deja leer: un grupo que falta contaría sus
    /// préstamos como ingreso.
    private static func leerPagosDePrestamo(context: ModelContext) throws -> Set<String> {
        let marcados = try leer(.prestamos, FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.isLoan }),
                                context: context)
        var ids: Set<String> = []
        for zona in Set(marcados.map(\.groupZoneID)) {
            let delGrupo = try leer(.pagosDelGrupo, FetchDescriptor<SplitSettlement>(
                predicate: #Predicate { $0.groupZoneID == zona }), context: context)
            for id in Self.pagosDePrestamo(Self.pagos(de: delGrupo)) { ids.insert(id.uuidString) }
        }
        return ids
    }

    /// El pago de grupo del que sale un registro: por su enlace o por la marca de la Bandeja que lo aprobó.
    private static func pagoDeGrupo(de tx: TransactionItem) -> String? {
        if let sid = tx.splitSettlementID { return sid }
        guard let marca = tx.approvedDraft, marca.statusRaw == DraftStatus.approved.rawValue else { return nil }
        return marca.splitSettlementID
    }

    // MARK: - Cuando una lectura falla

    // Una lectura que falla no es «no hay ventas ni préstamos»: leída así, esos cobros pasaban a ingresos. Valen los
    // identificadores de la última lectura buena de este almacén. Si no hubo ninguna, se apartan todos los cobros con
    // enlace: entre ellos puede ir un ingreso planificado, que vuelve a contar en cuanto el almacén se deja leer.

    enum Lectura: String { case ventas, prestamos, pagosDelGrupo, marcas }

    private struct Recuerdo {
        weak var almacen: ModelContainer?
        var ventas: Set<String>?
        var prestamos: Set<String>?
    }

    private static var recuerdo: Recuerdo?

    private static func recuerdo(de context: ModelContext) -> Recuerdo? {
        guard let recuerdo, recuerdo.almacen === context.container else { return nil }
        return recuerdo
    }

    private static func recordar(_ context: ModelContext, _ cambio: (inout Recuerdo) -> Void) {
        var nuevo = recuerdo(de: context) ?? Recuerdo(almacen: context.container)
        cambio(&nuevo)
        recuerdo = nuevo
    }

    private static func leer<T: PersistentModel>(_ lectura: Lectura, _ descriptor: FetchDescriptor<T>,
                                                 context: ModelContext) throws -> [T] {
        #if DEBUG
        if _testFallaAlLeer.contains(lectura) { throw CocoaError(.fileReadUnknown) }
        #endif
        return try context.fetch(descriptor)
    }

    private static let logger = Logger(subsystem: "com.yala", category: "Estadisticas")

    /// Rastro del fallo, también en producción: qué no se leyó y con qué se siguió. Sin importes ni nombres.
    private static func anotarFallo(_ lectura: Lectura, _ error: Error, respaldo: String) {
        logger.error("LECTURA FALLIDA \(lectura.rawValue, privacy: .public) — respaldo=\(respaldo, privacy: .public) error=\(String(describing: type(of: error)), privacy: .public)")
        #if DEBUG
        _testFallosAnotados.append("\(lectura.rawValue):\(respaldo)")
        #endif
    }

    #if DEBUG
    /// Solo para pruebas: las lecturas que fallan. Es estático: se vacía en un `defer`.
    static var _testFallaAlLeer: Set<Lectura> = []
    static var _testFallosAnotados: [String] = []

    static func _testReset() {
        _testFallaAlLeer = []
        _testFallosAnotados = []
        recuerdo = nil
    }
    #endif
}
