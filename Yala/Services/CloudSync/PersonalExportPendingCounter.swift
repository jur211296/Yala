//
//  PersonalExportPendingCounter.swift
//  Yala
//
//  Paso 9 del rediseño de sesiones: cuenta los cambios LOCALES del store personal que el espejo de
//  CloudKit todavía podría no haber subido. Es el número que la salida de emergencia del cierre privado
//  enseña («cambios que aún no llegaron a iCloud: N», decisión de Jürgen del 2026-09-09) y el cero que
//  autoriza a borrar. La decisión de qué transacción cuenta es pura y vive en
//  `PrivateSignOutExportGateLogic.isPendingLocalWrite`; aquí se lee el historial y se agrupa por objeto.
//
//  Cuenta OBJETOS distintos, no transacciones: un gasto editado tres veces es un cambio para quien lo
//  lee, y es también lo que el espejo sube (un registro por objeto).
//
//  El `> 0` sobre `updatedAttributes` descuenta la actualización SIN atributos. **Es cinturón, no el
//  mecanismo**: medido con mutante el 2026-09-11 (M15, quitarle el `> 0`), la reescritura idéntica de
//  `swiftdata-cloudkit.md` no llega hasta aquí — el historial no entrega NINGUNA actualización para
//  ella, ni siquiera una con la lista vacía, así que el cero de ese caso lo da el historial y no este
//  filtro. Ningún test lo mata, y por eso se dice aquí en vez de fingir que lo cubre.
//
//  **Lo creado y borrado después del ancla SÍ cuenta** (review adversarial del paso 9). El ancla es el
//  INICIO de un export, y ese export pudo llevarse el alta si la leyó del historial después de que se
//  guardara: entonces el objeto está en iCloud, el borrado tiene que viajar, y si no viaja el objeto
//  reaparece al restaurar. El borrado es un cambio del historial, así que el espejo lo exporta y el
//  contador vuelve a cero en el export siguiente. Contar de más cuesta una espera; netear resucitaba datos.
//
//  Solo lee: ningún `save()`, así que puede correr con un import en marcha sin tocar el invariante de
//  quiescencia del contexto compartido.
//
//  **Lo que la app escribe sola no es un cambio tuyo** (card «Cerrar sesión en una cuenta vacía dice “Cambios por
//  subir: 893”», 2026-11-19). Medido en el simulador: una cuenta nueva en iCloud privado, sin tocar nada, deja 80
//  objetos en el historial (11 categorías, 62 subcategorías y 7 avisos de serie); en un iPhone se suma un año de tipos
//  de cambio, una fila por día. Con un ancla anterior al alta —el ancla sobrevive al borrado del cierre— todo eso salía
//  como «Cambios por subir» y el cierre esperaba su subida. No cuentan:
//   - **los tipos de cambio** (`rebuildableEntityNames`), en cualquier cambio: son una caché que la app vuelve a bajar;
//     cada movimiento guarda su propia tasa e importe convertido;
//   - **lo que la app creó sola y nadie tocó después** (`untouchedAppDefaults`): solo con un ALTA tras el ancla y ningún
//     cambio ni borrado posterior, y solo si sigue siendo lo que la app vuelve a crear al entrar (categoría o
//     subcategoría de serie o de sistema; aviso de serie con sus valores de serie). Si la persona lo editó, cuenta.
//  Un borrado cuenta siempre (salvo de tipos de cambio): no se sabe si lo borrado estaba ya en iCloud.
//
//  **Y el mantenimiento que la app hace tras importar** (lote L07, 2-dic-2026; card «Instalación nueva por «Dividir gastos
//  con amigos»: un minuto de espera y el aviso de que se perderán 82 cambios»). Medido en el iPhone 14 con una instalación
//  nueva sobre un iCloud con datos: 679 «pendientes», ninguno de la persona (664 copias `tagIDs` reconstruidas, 5 `Tag.id`
//  reparados, 7 avisos de serie deduplicados, un borrador de un pago programado y su anotación en cuenta y subcategoría).
//  Tampoco cuentan: las copias CSV y los ids que solo repara la app (`appMaintainedAttributes`), el lado «muchos» de una
//  relación uno-a-muchos (`oneToManyInverseSides`), las deduplicaciones que la app firma
//  (`PrivateSignOutExportGateLogic.appMaintenanceAuthor`) y el borrador de un pago programado que nadie tocó. Un borrado
//  de la persona sigue contando siempre.
//

import Foundation
import os
import SwiftData

@MainActor
enum PersonalExportPendingCounter {

    /// Holgura del fetch por timestamp: se pide un segundo antes del ancla y el filtro exacto lo hace la
    /// lógica pura. El predicado `>` sobre `timestamp` es el que el motor ya usa en producción
    /// (`CloudSyncEngine.recoverIfHistoryTokenIncomparable`); no se estrena otro.
    nonisolated static let fetchSlack: TimeInterval = 1

    /// Solape entre la lectura fuera del hilo principal (`scanHistory`) y el tramo que se lee después en él: lo que se
    /// guardó mientras la lectura de fondo corría entra por el tramo aunque su hora sea unos segundos anterior a su
    /// llegada. Leer dos veces lo mismo no cuenta dos veces (se cuentan OBJETOS en conjuntos); dejar un hueco sí perdería.
    nonisolated static let scanOverlap: TimeInterval = 5

    /// Cambios locales pendientes de subir. `nil` = no hay forma honesta de dar un número:
    ///  - el historial no se pudo leer, o
    ///  - **no hay ancla** (nunca se vio un export con éxito) y hay escrituras locales: sin ancla no se sabe
    ///    cuáles viajaron ya, y un número inventado («3.412 cambios sin subir» a quien lo tiene todo en
    ///    iCloud) sería un aviso de pérdida falso. Sin ancla y sin escrituras locales sí es un cero honesto.
    ///
    /// El `nil` NUNCA es un cero: la espera lo trata como «no se puede demostrar» y jamás borra por él.
    ///
    /// El historial es por CONTAINER (tres stores); se acota al personal por NOMBRE DE ENTIDAD, que es la
    /// única vía: `storeIdentifier` no es un keypath soportado en el `#Predicate` de un `HistoryDescriptor`
    /// (medido en `GroupsDrainHistoryStoreAnchorTests`).
    ///
    /// **Con `scan`, en el hilo principal solo se lee lo nuevo** (lote «cierre de sesión y pruebas» de 2.3.1, card «Cerrar
    /// sesión congela Yala mientras cuenta»). Leer el historial entero aquí dejaba la app sin responder segundos (más de
    /// 30 en el CI) durante «Subiendo tus cambios a iCloud». El grueso lo lee `scanHistory` en otro hilo; aquí se suma el
    /// tramo desde poco antes de que empezara esa lectura y se termina igual que siempre. Cuenta lo mismo que la lectura
    /// entera (lo fija `YalaTests/CierreSesion231/`). Un `scan` de otra ancla no vale y se lee todo, como antes.
    static func pendingChangeCount(
        context: ModelContext, confirmedExportStart: Date?, since scan: HistoryScan? = nil
    ) -> Int? {
        var tally: HistoryTally
        let cutoff: Date?
        if let scan, scan.confirmedExportStart == confirmedExportStart, scan.clockHeldSteady() {
            tally = scan.tally
            cutoff = scan.deltaFrom
        } else {
            tally = HistoryTally()
            cutoff = confirmedExportStart.map { $0.addingTimeInterval(-fetchSlack) }
        }
        let transactions: [DefaultHistoryTransaction]
        do {
            transactions = try fetchTransactions(context: context, after: cutoff)
        } catch {
            #if DEBUG
            print("PersonalExportPendingCounter: Error leyendo el historial: \(error)")
            #endif
            return nil
        }
        tally.add(transactions, confirmedExportStart: confirmedExportStart,
                  personalEntityNames: CloudSyncEngine.personalStoreEntityNames,
                  inverseSides: oneToManyInverseSides(context: context))
        return finish(tally, context: context, confirmedExportStart: confirmedExportStart)
    }

    /// La lectura gruesa del historial, en otro hilo y con su propio contexto: el hilo principal queda libre mientras dura.
    /// Devuelve lo acumulado y desde dónde tiene que leer el tramo siguiente; `nil` si el historial no se pudo leer (el
    /// recuento lo lee entonces entero, como antes, y da su `nil` si tampoco puede).
    nonisolated static func scanHistory(
        container: ModelContainer, confirmedExportStart: Date?, personalEntityNames: Set<String>
    ) async -> HistoryScan? {
        await Task.detached(priority: .userInitiated) {
            let startedAt = Date()
            let startedAtMonotonic = ContinuousClock.now
            let context = ModelContext(container)
            let cutoff = confirmedExportStart.map { $0.addingTimeInterval(-fetchSlack) }
            let transactions: [DefaultHistoryTransaction]
            do {
                transactions = try fetchTransactions(context: context, after: cutoff)
            } catch {
                #if DEBUG
                print("PersonalExportPendingCounter: Error leyendo el historial fuera del hilo principal: \(error)")
                #endif
                return nil
            }
            var tally = HistoryTally()
            tally.add(transactions, confirmedExportStart: confirmedExportStart,
                      personalEntityNames: personalEntityNames,
                      inverseSides: oneToManyInverseSides(context: context))
            let overlapFrom = startedAt.addingTimeInterval(-scanOverlap)
            return HistoryScan(confirmedExportStart: confirmedExportStart,
                               deltaFrom: cutoff.map { max($0, overlapFrom) } ?? overlapFrom,
                               tally: tally, wallStart: startedAt, monotonicStart: startedAtMonotonic)
        }.value
    }

    /// Lo leído fuera del hilo principal: con qué ancla, desde dónde sigue el tramo y lo acumulado.
    nonisolated struct HistoryScan: Sendable {
        let confirmedExportStart: Date?
        let deltaFrom: Date
        let tally: HistoryTally
        /// La hora del sistema y la monotónica al empezar la lectura. El tramo se corta por la hora de cada transacción,
        /// que es la del sistema: si esa hora se movió más que el solape desde entonces (la persona cambió la hora, o el
        /// reloj se corrigió hacia atrás), un guardado de esa ventana podría llevar una hora anterior al corte y no entrar
        /// en ninguna de las dos lecturas. Entonces la lectura no se usa y se lee entero (review del lote, 7-dic-2026).
        let wallStart: Date
        let monotonicStart: ContinuousClock.Instant

        /// `false` si la hora del sistema avanzó distinto que el reloj monotónico más de lo que cubre el solape.
        func clockHeldSteady(now: Date = Date(), monotonicNow: ContinuousClock.Instant = .now) -> Bool {
            let monotonic = monotonicNow - monotonicStart
            let monotonicSeconds = Double(monotonic.components.seconds) + Double(monotonic.components.attoseconds) / 1e18
            return abs(now.timeIntervalSince(wallStart) - monotonicSeconds) < PersonalExportPendingCounter.scanOverlap / 2
        }
    }

    /// Lo acumulado del historial, por objeto. Sumar transacciones repetidas no cambia nada: son conjuntos.
    nonisolated struct HistoryTally: Sendable {
        // Altas y el resto por separado: una alta sin nada después puede ser algo que la app creó sola.
        var inserted: Set<PersistentIdentifier> = []
        var touched: Set<PersistentIdentifier> = []
        // Lote L07 · lo que borró una deduplicación firmada (`appMaintenanceAuthor`): ni su borrado ni su alta son de la
        // persona. El alta, aunque fuera de antes, ya no existe; si llegó a iCloud, la deduplicación de los otros
        // teléfonos la vuelve a quitar.
        var removedByApp: Set<PersistentIdentifier> = []
        #if DEBUG
        var why: [PersistentIdentifier: String] = [:]
        #endif

        /// Lote L07 · `inverseSides`: el lado «muchos» de una relación uno-a-muchos (`Account.inboxDrafts`) solo anota lo que
        /// cambió en el otro lado, que ya cuenta por sí mismo. Se lee del esquema, así que una relación nueva entra sola.
        mutating func add(
            _ transactions: [DefaultHistoryTransaction], confirmedExportStart: Date?,
            personalEntityNames: Set<String>, inverseSides: [String: Set<String>]
        ) {
            for transaction in transactions where transaction.author == PrivateSignOutExportGateLogic.appMaintenanceAuthor {
                for change in transaction.changes {
                    if case .delete = change { removedByApp.insert(change.changedPersistentIdentifier) }
                }
            }
            for transaction in transactions where PrivateSignOutExportGateLogic.isPendingLocalWrite(
                timestamp: transaction.timestamp,
                author: transaction.author,
                confirmedExportStart: confirmedExportStart
            ) {
                for change in transaction.changes {
                    let identifier = change.changedPersistentIdentifier
                    guard personalEntityNames.contains(identifier.entityName),
                          !PersonalExportPendingCounter.rebuildableEntityNames.contains(identifier.entityName) else { continue }
                    switch change {
                    case .insert:
                        inserted.insert(identifier)
                    case .delete:
                        touched.insert(identifier)
                        #if DEBUG
                        why[identifier] = "delete (autor \(transaction.author ?? "ninguno"))"
                        #endif
                    case .update(let update):
                        let ignored = inverseSides[identifier.entityName] ?? []
                        if PersonalExportPendingCounter.personUpdatedAttributeCount(update, ignoringNames: ignored) > 0 {
                            touched.insert(identifier)
                            #if DEBUG
                            why[identifier] = "update "
                                + PersonalExportPendingCounter.personUpdatedAttributeNames(update, ignoringNames: ignored)
                            #endif
                        }
                    @unknown default:
                        touched.insert(identifier)  // un cambio que no sabemos leer cuenta: el lado seguro
                    }
                }
            }
        }
    }

    /// El historial desde `cutoff` (exclusivo), o entero sin él.
    nonisolated static func fetchTransactions(
        context: ModelContext, after cutoff: Date?
    ) throws -> [DefaultHistoryTransaction] {
        if let cutoff {
            return try context.fetchHistory(
                HistoryDescriptor<DefaultHistoryTransaction>(predicate: #Predicate { $0.timestamp > cutoff }))
        }
        return try context.fetchHistory(HistoryDescriptor<DefaultHistoryTransaction>())
    }

    /// De lo acumulado al número: fuera lo que la app creó sola y nadie tocó, y lo que borró su mantenimiento.
    private static func finish(_ tally: HistoryTally, context: ModelContext, confirmedExportStart: Date?) -> Int? {
        let onlyInserted = tally.inserted.subtracting(tally.touched)
        let appDefaults = untouchedAppDefaults(among: onlyInserted, context: context).union(tally.removedByApp)
        let pending = tally.inserted.union(tally.touched).subtracting(appDefaults).count
        #if DEBUG
        // Lote L07 · el desglose de lo que se cuenta, por entidad y motivo: «82 cambios» en una instalación nueva no se
        // podía explicar sin él. Solo en DEBUG, en la consola del proceso.
        if pending > 0 {
            var lines: [String: Int] = [:]
            for id in tally.inserted.union(tally.touched).subtracting(appDefaults) {
                lines["\(id.entityName) · \(tally.why[id] ?? "insert")", default: 0] += 1
            }
            let detail = lines.sorted { $0.key < $1.key }.map { "\($0.value)× \($0.key)" }.joined(separator: " | ")
            print("PersonalExportPendingCounter: \(pending) pendientes (ancla \(confirmedExportStart.map { "\($0)" } ?? "ninguna")): \(detail)")
        }
        #endif
        if confirmedExportStart == nil { return pending == 0 ? 0 : nil }
        return pending
    }

    /// Entidades del store personal que la app reconstruye sola y que nunca son un cambio de la persona: los tipos de
    /// cambio vienen de la API y se vuelven a bajar al entrar (`ExchangeRateService.preloadHistoricalIfNeeded`).
    nonisolated static let rebuildableEntityNames: Set<String> = ["ExchangeRate"]

    /// De las altas sin nada posterior, las que la app vuelve a crear igual al entrar: categorías y subcategorías de
    /// serie o de sistema, y avisos de serie que siguen con sus valores de serie. Un fallo al leer devuelve `[]`: entonces
    /// todo cuenta, que es el lado seguro (esperar de más, nunca borrar algo de la persona sin subirlo).
    static func untouchedAppDefaults(
        among candidates: Set<PersistentIdentifier>, context: ModelContext
    ) -> Set<PersistentIdentifier> {
        guard !candidates.isEmpty else { return [] }
        do {
            if _testThrowOnDefaultsFetch { throw CocoaError(.fileReadUnknown) }
            var defaults: Set<PersistentIdentifier> = []
            for category in try context.fetch(FetchDescriptor<Category>(
                predicate: #Predicate { $0.isDefaultSeed || $0.isSystem })) {
                defaults.insert(category.persistentModelID)
            }
            for subcategory in try context.fetch(FetchDescriptor<Subcategory>(
                predicate: #Predicate { $0.isDefaultSeed || $0.isSystem })) {
                defaults.insert(subcategory.persistentModelID)
            }
            let serie = Dictionary(
                NotificationItem.createDefaults().map { ($0.typeRaw, NotificationDefaultShape($0)) },
                uniquingKeysWith: { first, _ in first })
            for notification in try context.fetch(FetchDescriptor<NotificationItem>())
            where serie[notification.typeRaw] == NotificationDefaultShape(notification) {
                defaults.insert(notification.persistentModelID)
            }
            // Lote L07 · el borrador que la app deja sola para un pago programado que venció (`ScheduledPaymentDraftService`).
            // Cualquier teléfono con ese pago lo vuelve a dejar; si la persona lo tocó, ya no es un alta sola y cuenta.
            let payments = Set(try context.fetch(FetchDescriptor<ScheduledPayment>()).map { $0.id.uuidString })
            for draft in try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate { $0.sourceScheduledPaymentID != nil }))
            where draft.sourceScheduledPaymentID.map(payments.contains) == true {
                defaults.insert(draft.persistentModelID)
            }
            return candidates.intersection(defaults)
        } catch {
            #if DEBUG
            print("PersonalExportPendingCounter: Error leyendo lo creado por la app: \(error)")
            #endif
            return []
        }
    }

    /// Seam de test: hace fallar la lectura de lo creado por la app DENTRO del `do`, para fijar que un fallo cuenta todo.
    /// Estático: resetéalo en `defer`.
    static var _testThrowOnDefaultsFetch = false

    /// Lo que la persona puede cambiar de un aviso. Igual al de serie ⇒ entrar en Yala lo vuelve a crear idéntico.
    ///
    /// La configuración de los informes se compara DECODIDA: es un JSON cuyo orden de claves cambia de una codificación a
    /// otra (medido en la suite, 2026-11-19: dos avisos de serie salían «distintos» unas corridas sí y otras no).
    private struct NotificationDefaultShape: Equatable {
        let name: String, text: String, hour: Int, minute: Int, isActive: Bool
        let iconName: String, colorHex: String, report: ReportConfig?, weekdaysRaw: String?
        init(_ item: NotificationItem) {
            name = item.name; text = item.text; hour = item.hour; minute = item.minute; isActive = item.isActive
            iconName = item.iconName; colorHex = item.colorHex; weekdaysRaw = item.weekdaysRaw
            report = item.configurationData.flatMap { ReportConfig.fromData($0) }
        }
    }

    /// Atributos que solo escribe la app, y que cualquier teléfono vuelve a calcular igual al arrancar. Medido en el
    /// simulador (2026-11-19): el segundo arranque de una cuenta nueva escribe el papel de sistema de tres subcategorías de
    /// serie (`SubcategorySystemRoleBackfill`, en cada arranque), y sin esto salían como «3 cambios por subir».
    ///
    /// **Lote L07 (2-dic-2026), medido en el iPhone 14 con una instalación nueva sobre un iCloud con datos:** tras importar,
    /// `migrateShortcutIDsAndRebuildCSVMirrors` repara las etiquetas con id repetido (`Tag.id`) y reconstruye las copias
    /// CSV de las etiquetas, cuentas y subcategorías (664 registros con `tagIDs`). La persona no escribe nunca un `id` ni una
    /// copia sola: cuando cambia etiquetas o filtros, cambia también la relación real (`tags`, `subcategories`…), y esa
    /// cuenta.
    nonisolated(unsafe) static let appMaintainedAttributes: Set<AnyKeyPath> = [
        \Subcategory.systemRoleRaw,
        \Tag.id,
        \TransactionItem.tagIDs, \InboxDraft.tagIDs, \FavoritePayment.tagIDs, \ScheduledPayment.tagIDs,
        \Budget.subcategoryIDs, \Budget.accountIDs, \Budget.tagIDs,
        // La marca «Sugerido por Yala IA» (YAL-937): la copia la app, también al arrancar.
        \InboxDraft.aiSuggestionRaw,
    ]

    /// Por entidad, los nombres de sus relaciones «a muchos» cuyo inverso es «a uno»: el lado que solo anota.
    /// Las de muchos-a-muchos (`TransactionItem.tags`) NO entran: ahí el cambio de la persona vive en los dos lados.
    nonisolated static func oneToManyInverseSides(context: ModelContext) -> [String: Set<String>] {
        let schema = context.container.schema
        let byName = Dictionary(schema.entities.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        var sides: [String: Set<String>] = [:]
        for entity in schema.entities {
            for relationship in entity.relationships where !relationship.isToOneRelationship {
                guard let destination = byName[relationship.destination] else { continue }
                let inverse = destination.relationships.first { other in
                    other.destination == entity.name
                        && (other.name == relationship.inverseName || other.inverseName == relationship.name)
                }
                if let inverse, inverse.isToOneRelationship {
                    sides[entity.name, default: []].insert(relationship.name)
                }
            }
        }
        return sides
    }

    /// El nombre de la propiedad de un keypath de historial: `\Account.inboxDrafts` → `inboxDrafts`.
    nonisolated static func attributeName(_ keyPath: AnyKeyPath) -> String { attributeLabel(keyPath).name }

    /// El texto de un keypath y el nombre de su propiedad, **recordados**: describir un keypath busca su símbolo recorriendo
    /// la tabla del binario (`dladdr`), y hacerlo en cada atributo de cada cambio era casi todo el coste del recuento
    /// (perfilado el 2026-12-16, YAL-488). Con 60.000 cambios de historial el cierre se quedaba 70 s en «Quitando tus
    /// datos…» antes de empezar su espera de 45 s. Los atributos del esquema son unos cientos: no crece.
    nonisolated private static func attributeLabel(_ keyPath: AnyKeyPath) -> AttributeLabel {
        attributeLabels.withLockUnchecked { cache in
            if let known = cache.labels[keyPath] { return known }
            let text = String(describing: keyPath)
            let label = AttributeLabel(text: text, name: text.split(separator: ".").last.map(String.init) ?? text)
            cache.labels[keyPath] = label
            cache.described += 1
            return label
        }
    }

    nonisolated private struct AttributeLabel {
        let text: String
        let name: String
    }

    nonisolated private struct AttributeLabelCache {
        var labels: [AnyKeyPath: AttributeLabel] = [:]
        /// Cuántos keypaths se han descrito de verdad. Lo lee el test que fija que no se repite por cambio.
        var described = 0
    }

    nonisolated private static let attributeLabels =
        OSAllocatedUnfairLock<AttributeLabelCache>(uncheckedState: AttributeLabelCache())

    nonisolated static var _testDescribedAttributeCount: Int { attributeLabels.withLockUnchecked { $0.described } }

    /// Abre el existencial del update para contar sus atributos (el tipo del modelo es su `associatedtype`), sin los que
    /// solo escribe la app (`appMaintainedAttributes`).
    nonisolated fileprivate static func personUpdatedAttributeCount<U: HistoryUpdate>(_ update: U, ignoringNames: Set<String>) -> Int {
        personAttributes(update.updatedAttributes.map { $0 as AnyKeyPath }, ignoringNames: ignoringNames).count
    }

    /// Los atributos de un cambio que cuentan como de la persona. Puro sobre keypaths, para probarlo sin historial.
    nonisolated static func personAttributes(_ keyPaths: [AnyKeyPath], ignoringNames: Set<String>) -> [AnyKeyPath] {
        keyPaths.filter { !appMaintainedAttributes.contains($0) && !ignoringNames.contains(attributeName($0)) }
    }

    #if DEBUG
    /// Los atributos que cuentan, para el desglose de la consola.
    nonisolated fileprivate static func personUpdatedAttributeNames<U: HistoryUpdate>(_ update: U, ignoringNames: Set<String>) -> String {
        personAttributes(update.updatedAttributes.map { $0 as AnyKeyPath }, ignoringNames: ignoringNames)
            .map { attributeLabel($0).text }.sorted().joined(separator: ",")
    }
    #endif
}
