//
//  BridgeBranchLogic.swift
//  Yala
//
//  Pure-logic helper que decide qué path ejecutar el bridge en Caso A según
//  el modo (usageMode + opt-out effective). Testeable sin SwiftData/ModelContext.
//
//  El bridge real (`GroupTransactionBridge.bridgeExpense`) tiene branches `if/return`
//  equivalentes — este helper espeja la lógica para validar cobertura via tests.
//

import Foundation

enum BridgeBranchLogic {

    /// Path a ejecutar en Caso A (current user es payer del expense).
    enum CaseAPath: Equatable {
        /// Sin vida personal en este teléfono: no hay cuentas donde poner el gasto, así que el par es
        /// virtual entero (TX1 virtual -myShare + TX2 virtual +totalAmount).
        case virtualPairWithoutAccounts
        /// Bridge effective OFF: solo TX virtual -myShare (idéntico a Caso B).
        case optoutVirtualOnly
        /// Con vida personal + bridge effective ON: TX real en cuenta personal + TX virtual lent.
        case fullPair
    }

    /// Resuelve el path para Caso A.
    /// - Parameters:
    ///   - isGroupsOnlySession: no hay sesión privada en este dispositivo (`PrivateSessionMark`).
    ///   - effectiveBridgeEnabled: resultado de `BridgeResolverLogic.computeEffective`.
    static func decideCaseAPath(
        isGroupsOnlySession: Bool,
        effectiveBridgeEnabled: Bool
    ) -> CaseAPath {
        if isGroupsOnlySession { return .virtualPairWithoutAccounts }
        if !effectiveBridgeEnabled { return .optoutVirtualOnly }
        return .fullPair
    }

    /// Qué TX virtual crear en los paths "virtual-only" (Caso B + Caso A bridge-OFF),
    /// según si coexiste una TX real `-total` para el mismo gasto.
    enum VirtualReconciliation: Equatable {
        /// Sin TX real → virtual `-myShare` (mi costo directo). Bridge-OFF puro sin opt-in.
        case myShareCost
        /// Coexiste TX real `-total` y `lent > 0` → virtual `+lent` "Préstamo a grupos".
        /// Net (real `-total` + virtual `+lent`) = `-myShare`. Idéntico a bridge-ON Caso A.
        case lendingToCompensateReal
        /// Coexiste TX real `-total` pero `lent == 0` (yo solo en el split) → sin virtual.
        /// El real `-total` ya ES mi costo total.
        case noVirtual
    }

    /// Decide el virtual a crear dado si existe una TX real `-total` y cuánto presté.
    /// Reconciliar a `+lent` cuando hay real evita el doble conteo (B6-25): el virtual
    /// `-myShare` con mismo signo que el real `-total` se sumaba en totales/feed/stats.
    /// - Parameters:
    ///   - hasRealTx: hay (o se acaba de crear) una TX en cuenta real para este gasto.
    ///   - lentAmount: `total - myShare` (lo que presté al grupo).
    static func decideVirtualReconciliation(
        hasRealTx: Bool,
        lentAmount: Double
    ) -> VirtualReconciliation {
        guard hasRealTx else { return .myShareCost }
        return lentAmount > 0 ? .lendingToCompensateReal : .noVirtual
    }

    // MARK: - Partición del cleanup de TX virtuales (Caso B preserve+update)

    /// Forma de una TX virtual existente (cuenta sistema, mismo `splitExpenseID`) para
    /// clasificarla en el cleanup del bridge. Valores planos → testeable sin `ModelContext`.
    struct VirtualTxShape: Equatable {
        /// La TX no tiene subcategoría (nunca clasificada).
        let subcategoryIsNil: Bool
        /// Su subcategoría es de sistema (solo relevante si `!subcategoryIsNil`).
        let subcategoryIsSystem: Bool
        /// Porta metadatos del usuario: subcat de usuario, tags, o `needOverride`.
        let hasUserMetadata: Bool
        /// Fecha del gasto (para desempate por antigüedad).
        let date: Date
        /// Timestamp de creación (desempate estable secundario).
        let createdAt: Date
        /// Grupos B: pata derivada de una línea de tu parte (lleva la marca `{"of":…}`). No compite por quedarse:
        /// el puente la recrea o la actualiza desde la receta, así que la partición la aparta (`derivedLineIndices`).
        var isDerivedLine: Bool = false
        /// Grupos B: lleva la receta de líneas (o algo que puede serlo y este build no entiende). Gana la conservación
        /// por delante de los metadatos: perderla rehace tu parte en una línea y borra lo que otro aparato escribió.
        var carriesRecipe: Bool = false

        /// La que puede ser tu parte: sin categoría o con una tuya (o con la receta), y no la pata derivada de una línea.
        /// Dos del mismo gasto son una repetida.
        var isClassifiable: Bool {
            !isDerivedLine && (carriesRecipe || subcategoryIsNil || !subcategoryIsSystem)
        }
    }

    /// ¿Aprobar el borrador de categoría tiene que conciliar antes las patas del gasto? (card YAL-123). Solo con tu parte
    /// repetida en «Grupos» —dos dispositivos puentearon el mismo gasto antes de cruzarse— y solo donde el puente deja tu
    /// parte en «Grupos»: pagó otro, o pagaste tú sin par real. Con el par real, re-puentear quitaría la pata que la
    /// persona acaba de clasificar para pedir una cuenta.
    static func reconcilesRepeatedShare(classifiableLegs: Int, isPayer: Bool, caseAPath: CaseAPath) -> Bool {
        classifiableLegs > 1 && (!isPayer || caseAPath != .fullPair)
    }

    /// Resultado de particionar las TX virtuales: el índice de la ÚNICA clasificable a
    /// preservar (portadora de metadatos del Caso B `-myShare`), y los índices a borrar
    /// (derivadas: lent/opening-balance con subcat de sistema + clasificables duplicadas
    /// perdedoras).
    struct VirtualTxPartition: Equatable {
        /// Índice de la TX clasificable a preservar (nil si ninguna es clasificable).
        let preservedIndex: Int?
        /// Índices a borrar (orden estable ascendente).
        let deletedIndices: [Int]
        /// Grupos B: índices de las patas derivadas de una línea. Ni se conservan ni se borran aquí: decide el puente,
        /// según aplique la receta o no.
        var derivedLineIndices: [Int] = []
    }

    /// Particiona las TX virtuales de un gasto entre la clasificable a preservar y las
    /// derivadas/duplicadas a borrar.
    ///
    /// **Clasificable** = `subcategoryIsNil || !subcategoryIsSystem`. Es la única virtual
    /// que puede portar metadatos del usuario (la `-myShare` del Caso B, cuya subcat es nil
    /// o de usuario). Las derivadas (lent `loanToGroups`, opening balance) nacen SIEMPRE con
    /// subcat de sistema → nunca clasificables.
    ///
    /// **Duplicadas clasificables** (bug histórico de delete+recreate con UUIDs distintos):
    /// gana la que tenga metadatos del usuario; empate → la más antigua por `date`, luego
    /// `createdAt`, luego índice (determinista). Las perdedoras se borran.
    ///
    /// Residual documentado: el determinismo es por-INPUT — dos devices
    /// con duplicadas aún no sincronizadas pueden elegir winners DISTINTOS y borrarse
    /// mutuamente (ventana transitoria sin `-myShare`, misma clase que el hazard I11-4 de
    /// CLAUDE.md). Auto-sana: el siguiente re-bridge recrea la virtual; en estado sincronizado
    /// ambos devices convergen al mismo winner.
    static func partitionVirtualTxs(_ shapes: [VirtualTxShape]) -> VirtualTxPartition {
        var classifiable: [Int] = []
        var derived: [Int] = []
        var derivedLines: [Int] = []
        for (i, s) in shapes.enumerated() {
            if s.isDerivedLine {
                derivedLines.append(i)
            } else if s.isClassifiable {
                classifiable.append(i)
            } else {
                derived.append(i)
            }
        }
        guard !classifiable.isEmpty else {
            return VirtualTxPartition(
                preservedIndex: nil, deletedIndices: derived.sorted(), derivedLineIndices: derivedLines)
        }
        let winner = classifiable.min { a, b in
            let sa = shapes[a], sb = shapes[b]
            // Prioridad: la que lleva la receta, luego con metadatos de usuario.
            if sa.carriesRecipe != sb.carriesRecipe { return sa.carriesRecipe }
            if sa.hasUserMetadata != sb.hasUserMetadata { return sa.hasUserMetadata }
            // Empate → más antigua (date, luego createdAt, luego índice).
            if sa.date != sb.date { return sa.date < sb.date }
            if sa.createdAt != sb.createdAt { return sa.createdAt < sb.createdAt }
            return a < b
        }!
        let deleted = (derived + classifiable.filter { $0 != winner }).sorted()
        return VirtualTxPartition(preservedIndex: winner, deletedIndices: deleted, derivedLineIndices: derivedLines)
    }
}
