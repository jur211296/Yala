//
//  DevolucionesService.swift
//  Yala
//
//  Unir devoluciones a su gasto, soltarlas y eliminarlas (propuesta E, 2.4). Una devolución es un registro real: sube la
//  cuenta el día que llegó y lleva la categoría del gasto. Lo único que la une es `TransactionItem.refundBagID`, el mismo
//  texto en el gasto y en todas las suyas. Los importes no se tocan nunca: «mi parte» se calcula al leer
//  (`BolsaDelGastoLogic`, `GroupBridgeStatsAdjustment`).
//
//  Lo que se suelta pasa a ser un ingreso en «Reembolsos». El gasto conserva su `refundBagID` aunque se quede sin
//  devoluciones: otro teléfono sin conexión pudo sumarle una, y con el texto borrado llegaría huérfana.
//

import Foundation
import SwiftData

@MainActor
enum DevolucionesService {

    enum Fallo: Error, Equatable {
        /// Lo elegido como gasto no lo es: importe en positivo, transferencia, ajuste, préstamo, venta o gasto de grupo.
        case noEsUnGasto
        /// Lo que llega no puede ser una devolución: importe en negativo, transferencia, ajuste, préstamo, venta o grupo.
        case noEsUnaDevolucion
    }

    // MARK: - Leer

    /// Todas las filas de la unión de `tx`, de todo el historial, sin las que esperan su borrado con «Deshacer».
    static func union(de tx: TransactionItem, context: ModelContext) throws -> [TransactionItem] {
        guard let bolsa = tx.refundBagID, !bolsa.isEmpty else { return [] }
        return RecordPendingDeletion.shared.visible(try filas(bolsas: [bolsa], context: context))
    }

    /// El gasto al que pertenece `tx` (él mismo, si es el gasto). `nil` sin unión, o si el gasto aún no llegó por la nube.
    static func gasto(de tx: TransactionItem, context: ModelContext) throws -> TransactionItem? {
        elegirGasto(try union(de: tx, context: context))
    }

    /// Las devoluciones de un gasto, de la más antigua a la más nueva. Vacío si `gasto` no es el gasto de su unión.
    static func devoluciones(de gasto: TransactionItem, context: ModelContext) throws -> [TransactionItem] {
        let filas = try union(de: gasto, context: context)
        guard elegirGasto(filas)?.persistentModelID == gasto.persistentModelID else { return [] }
        return filas.filter { esPositivaSinTipo($0) }.sorted { $0.date < $1.date }
    }

    /// Lo que pagaste, lo devuelto y tu parte, en la moneda del gasto. `nil` si el gasto no tiene devoluciones.
    static func resumen(
        de gasto: TransactionItem, context: ModelContext, converter: CurrencyConverting = CurrencyConverter.shared
    ) throws -> BolsaDelGastoLogic.Resumen? {
        let suyas = try devoluciones(de: gasto, context: context)
        guard !suyas.isEmpty else { return nil }
        return resumen(gasto: gasto, devoluciones: suyas, converter: converter)
    }

    /// Cómo quedaría el gasto al sumarle `devolucion`: para avisar si se pasa, antes de guardar.
    static func resumen(
        de gasto: TransactionItem, sumando devolucion: TransactionItem, context: ModelContext,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) throws -> BolsaDelGastoLogic.Resumen {
        let otras = try devoluciones(de: gasto, context: context)
            .filter { $0.persistentModelID != devolucion.persistentModelID }
        return resumen(gasto: gasto, devoluciones: otras + [devolucion], converter: converter)
    }

    private static func resumen(
        gasto: TransactionItem, devoluciones: [TransactionItem], converter: CurrencyConverting
    ) -> BolsaDelGastoLogic.Resumen {
        BolsaDelGastoLogic.resumen(gasto: gasto.amount, devoluciones: devoluciones.map {
            GroupBridgeStatsAdjustment.refundInExpenseCurrency($0, expense: gasto, converter: converter).value
        })
    }

    /// `true` si `tx` puede recibir devoluciones: un gasto tuyo corriente.
    static func puedeRecibirDevoluciones(_ tx: TransactionItem, context: ModelContext) -> Bool {
        tx.amount < 0 && esCorriente(tx, context: context)
    }

    /// `true` si `tx` puede ser la devolución de un gasto: dinero que entró, corriente.
    static func puedeSerDevolucion(_ tx: TransactionItem, context: ModelContext) -> Bool {
        tx.amount > 0 && esCorriente(tx, context: context)
    }

    // MARK: - Unir y soltar

    /// Une `devolucion` a `gasto`: comparten el texto de la unión y la devolución toma la categoría del gasto. Si ya
    /// estaba unida a otro gasto, cambia de gasto.
    static func enlazar(_ devolucion: TransactionItem, con gasto: TransactionItem, context: ModelContext) throws {
        try unir(devolucion, con: gasto, context: context)
        try guardar(context)
    }

    /// Lo mismo que `enlazar`, sin guardar: para quien guarda la devolución y su unión a la vez (el formulario).
    static func unir(_ devolucion: TransactionItem, con gasto: TransactionItem, context: ModelContext) throws {
        guard puedeRecibirDevoluciones(gasto, context: context) else { throw Fallo.noEsUnGasto }
        guard puedeSerDevolucion(devolucion, context: context) else { throw Fallo.noEsUnaDevolucion }
        let bolsa: String
        // Un segundo gasto en la misma unión no manda: una devolución nueva iría al otro. Estrena unión propia.
        if let actual = gasto.refundBagID, !actual.isEmpty,
           try self.gasto(de: gasto, context: context)?.persistentModelID == gasto.persistentModelID {
            bolsa = actual
        } else {
            bolsa = UUID().uuidString
            gasto.refundBagID = bolsa
        }
        if devolucion.refundBagID != bolsa { devolucion.refundBagID = bolsa }
        ponerCategoria(de: gasto, a: devolucion)
    }

    /// «Quitar de este gasto»: la devolución pasa a ingreso en «Reembolsos» y el gasto recupera ese monto.
    static func quitarUnion(_ devolucion: TransactionItem, context: ModelContext) throws {
        guard devolucion.refundBagID != nil, devolucion.amount > 0 else { return }
        try pasarAReembolsos([devolucion], context: context)
        try guardar(context)
    }

    // MARK: - Eliminar

    enum AlcanceDelBorrado {
        /// Solo el gasto: sus devoluciones quedan como ingreso en «Reembolsos», porque el dinero sigue en tu cuenta.
        case soloElGasto
        /// El gasto y todas sus devoluciones.
        case conSusDevoluciones
    }

    static func eliminar(_ gasto: TransactionItem, alcance: AlcanceDelBorrado, context: ModelContext) throws {
        switch alcance {
        case .soloElGasto:
            try soltarDevoluciones(deLosQueSeBorran: [gasto], context: context)
        case .conSusDevoluciones:
            for devolucion in try devoluciones(de: gasto, context: context) { context.delete(devolucion) }
        }
        context.delete(gasto)
        try guardar(context)
    }

    /// Elimina una devolución: el gasto recupera ese monto sin tocarlo, porque «mi parte» se calcula al leer.
    static func eliminarDevolucion(_ devolucion: TransactionItem, context: ModelContext) throws {
        context.delete(devolucion)
        try guardar(context)
    }

    // MARK: - Para quien edita o borra por su cuenta (no guardan)

    /// Antes de borrar `registros`: las devoluciones de los gastos que se van, y que no se borran también, pasan a
    /// «Reembolsos». Sin esto quedarían restando de una categoría sin su gasto.
    static func soltarDevoluciones(deLosQueSeBorran registros: [TransactionItem], context: ModelContext) throws {
        try pasarAReembolsos(devolucionesSinElegir(registros, context: context), context: context)
    }

    /// `soltarDevoluciones` para quien borra sin preguntar y no puede parar si falla la lectura (deshacer un guardado o un
    /// pago): el borrado sigue y la devolución queda unida a un gasto que ya no está, que cuenta igual en tu saldo.
    static func soltarSiSePuede(deLosQueSeBorran registros: [TransactionItem], context: ModelContext) {
        do {
            try soltarDevoluciones(deLosQueSeBorran: registros, context: context)
        } catch {
            #if DEBUG
            print("DevolucionesService: Error: \(error)")
            #endif
        }
    }

    /// Las devoluciones a la vista que se quedarían sin su gasto al eliminar `registros`. Las que también se eliminan no
    /// cuentan.
    static func devolucionesQueQuedan(
        alEliminar registros: [TransactionItem], context: ModelContext
    ) throws -> [TransactionItem] {
        RecordPendingDeletion.shared.visible(try devolucionesSinElegir(registros, context: context))
    }

    /// «Eliminar solo el gasto» con «Deshacer»: las devoluciones pasan a «Reembolsos» en el acto y se guarda. El gasto espera
    /// unos segundos, y con él escondido y ellas aún unidas restarían solas de su categoría. Devuelve, por gasto, lo que hace
    /// falta para unirlas otra vez.
    static func soltarParaEliminar(
        _ registros: [TransactionItem], context: ModelContext
    ) throws -> [PersistentIdentifier: DevolucionesSueltas] {
        let seVan = Set(registros.map(\.persistentModelID))
        var fotos: [PersistentIdentifier: DevolucionesSueltas] = [:]
        for (gasto, suyas) in try unionesDeLosGastos(registros, context: context) {
            let quedan = suyas.filter { !seVan.contains($0.persistentModelID) }
            guard !quedan.isEmpty else { continue }
            var foto = DevolucionesSueltas(quedan)
            try pasarAReembolsos(quedan, context: context)
            foto.sellar()
            fotos[gasto.persistentModelID] = foto
        }
        if !fotos.isEmpty { try guardar(context) }
        return fotos
    }

    /// `soltarParaEliminar` para un borrado con «Deshacer» que no pregunta por las devoluciones: lo que hay que rehacer si vuelve
    /// cada registro. Si falla la lectura no se suelta nada aquí; lo hace el borrado al vencer.
    static func soltarMientrasEspera(
        _ ids: [PersistentIdentifier], context: ModelContext
    ) -> [PersistentIdentifier: @MainActor () -> Void] {
        do {
            let registros = try ids.compactMap { id in
                try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.persistentModelID == id })).first
            }
            return try soltarParaEliminar(registros, context: context)
                .mapValues { sueltas in { sueltas.unirDeNuevo(context: context) } }
        } catch {
            #if DEBUG
            print("DevolucionesService: Error: \(error)")
            #endif
            return [:]
        }
    }

    /// Las devoluciones de `registros` cuyo gasto está a la vista y no está entre ellos: su categoría es la de su gasto, y una
    /// edición múltiple no se la cambia.
    static func siguenASuGasto(
        _ registros: [TransactionItem], context: ModelContext
    ) throws -> Set<PersistentIdentifier> {
        let devoluciones = registros.filter { $0.refundBagID?.isEmpty == false && esPositivaSinTipo($0) }
        guard !devoluciones.isEmpty else { return [] }
        let elegidos = Set(registros.map(\.persistentModelID))
        let bolsas = Set(devoluciones.compactMap(\.refundBagID))
        let conGastoFuera = Dictionary(grouping: try filas(bolsas: bolsas, context: context)) { $0.refundBagID ?? "" }
            .filter { _, filas in
                guard let gasto = elegirGasto(filas) else { return false }
                return !elegidos.contains(gasto.persistentModelID)
            }
        return Set(devoluciones.filter { conGastoFuera[$0.refundBagID ?? ""] != nil }.map(\.persistentModelID))
    }

    /// Antes de escribir la edición de `registro`: suelta la unión que deja de valer. Una devolución a la que le quitaron el
    /// gasto sale de la unión; un gasto que pasa a ingreso deja sus devoluciones en «Reembolsos». Una devolución cuyo gasto
    /// aún no llegó por la nube conserva la suya: nadie pudo quitarle lo que no se ve.
    static func antesDeEditar(
        _ registro: TransactionItem, nuevoImporte: Double, conGasto: Bool, context: ModelContext
    ) throws {
        guard let bolsa = registro.refundBagID, !bolsa.isEmpty else { return }
        if registro.amount < 0 {
            guard nuevoImporte > 0 else { return }
            try soltarDevoluciones(deLosQueSeBorran: [registro], context: context)
            registro.refundBagID = nil
        } else if try nuevoImporte < 0 || (!conGasto && gasto(de: registro, context: context) != nil) {
            registro.refundBagID = nil
        }
    }

    /// Tras cambiar la categoría de `registros`: las devoluciones de los gastos cambiados la siguen.
    static func llevarCategoria(deLosGastos registros: [TransactionItem], context: ModelContext) throws {
        for (gasto, suyas) in try unionesDeLosGastos(registros, context: context) {
            for devolucion in suyas { ponerCategoria(de: gasto, a: devolucion) }
        }
    }

    // MARK: - Piezas

    static func esPositivaSinTipo(_ tx: TransactionItem) -> Bool {
        tx.amount > 0 && tx.balanceAdjustmentType == nil
    }

    static func elegirGasto(_ filas: [TransactionItem]) -> TransactionItem? {
        let candidatas = filas.filter { $0.balanceAdjustmentType == nil }
        let manda = BolsaDelGastoLogic.gastoQueManda(candidatas.map {
            BolsaDelGastoLogic.Fila(
                id: $0.persistentModelID, importe: $0.amount, fecha: $0.date, desempate: $0.syncID?.uuidString ?? "")
        })
        return candidatas.first { $0.persistentModelID == manda?.id }
    }

    private static func filas(bolsas: Set<String>, context: ModelContext) throws -> [TransactionItem] {
        let ids = bolsas.map(Optional.some)
        return try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { ids.contains($0.refundBagID) }))
            .filter { !$0.isDeleted }
    }

    /// Cada gasto de `registros` que manda en su unión, con sus devoluciones. Una consulta para todos.
    private static func unionesDeLosGastos(
        _ registros: [TransactionItem], context: ModelContext
    ) throws -> [(gasto: TransactionItem, devoluciones: [TransactionItem])] {
        let bolsas = Set(registros.filter { $0.amount < 0 }.compactMap(\.refundBagID)).filter { !$0.isEmpty }
        guard !bolsas.isEmpty else { return [] }
        let elegidos = Set(registros.map(\.persistentModelID))
        return Dictionary(grouping: try filas(bolsas: bolsas, context: context)) { $0.refundBagID ?? "" }.values
            .compactMap { filas in
                guard let gasto = elegirGasto(filas), elegidos.contains(gasto.persistentModelID) else { return nil }
                return (gasto, filas.filter { esPositivaSinTipo($0) })
            }
    }

    /// Las devoluciones de los gastos de `registros` que no están también en `registros`.
    static func devolucionesSinElegir(
        _ registros: [TransactionItem], context: ModelContext
    ) throws -> [TransactionItem] {
        let elegidos = Set(registros.map(\.persistentModelID))
        return try unionesDeLosGastos(registros, context: context).flatMap(\.devoluciones)
            .filter { !elegidos.contains($0.persistentModelID) }
    }

    /// Un registro tuyo corriente: ni transferencia ni ajuste, ni de un grupo, ni de un préstamo o de una venta.
    private static func esCorriente(_ tx: TransactionItem, context: ModelContext) -> Bool {
        tx.balanceAdjustmentType == nil && tx.transferPairID == nil
            && tx.splitExpenseID == nil && tx.splitSettlementID == nil
            && !PrestamosEnEstadisticas.filas(de: [tx], context: context).contains(tx.persistentModelID)
    }

    private static func ponerCategoria(de gasto: TransactionItem, a devolucion: TransactionItem) {
        if devolucion.subcategory?.persistentModelID != gasto.subcategory?.persistentModelID {
            devolucion.subcategory = gasto.subcategory
        }
        if devolucion.category?.persistentModelID != gasto.category?.persistentModelID {
            devolucion.category = gasto.category
        }
    }

    private static func pasarAReembolsos(_ devoluciones: [TransactionItem], context: ModelContext) throws {
        guard !devoluciones.isEmpty else { return }
        let reembolsos = try subcategoriaDeReembolsos(context: context)
        for devolucion in devoluciones {
            devolucion.refundBagID = nil
            // Sin «Reembolsos» queda sin categoría: con el importe en positivo, cuenta como ingreso igual.
            devolucion.subcategory = reembolsos
            devolucion.category = reembolsos?.category
        }
    }

    /// «Reembolsos», la subcategoría de ingreso de fábrica. Se busca por su nombre en cualquiera de los idiomas de la app:
    /// quien cambió de idioma la conserva con el nombre de antes. `nil` si la persona la borró o la renombró; una lectura que
    /// falla lanza, para no dejar sin categoría lo que sí la tiene.
    static func subcategoriaDeReembolsos(context: ModelContext) throws -> Subcategory? {
        let deIngreso = try context.fetch(FetchDescriptor<Subcategory>())
            .filter { !$0.isDeleted && !$0.isAnySystem && $0.category?.isIncome == true }
        let actual = L10n.Subcategory.refunds
        let nombres = nombresDeReembolsos
        let candidatas = deIngreso.filter { $0.name == actual }
        let elegibles = candidatas.isEmpty ? deIngreso.filter { nombres.contains($0.name) } : candidatas
        return elegibles.min {
            ($0.isDefaultSeed ? 0 : 1, $0.shortcutID.uuidString) < ($1.isDefaultSeed ? 0 : 1, $1.shortcutID.uuidString)
        }
    }

    private static let nombresDeReembolsos: Set<String> = Set(Bundle.main.localizations.compactMap { idioma in
        guard let ruta = Bundle.main.path(forResource: idioma, ofType: "lproj"), let bundle = Bundle(path: ruta)
        else { return nil }
        let nombre = bundle.localizedString(forKey: "subcategory.refunds", value: "", table: nil)
        return nombre.isEmpty ? nil : nombre
    })

    private static func guardar(_ context: ModelContext) throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()
    }
}
