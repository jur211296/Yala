//
//  ReverseICloudPriorDataLogic.swift
//  Yala
//
//  «Volver a iCloud» no suma sin avisar lo que ya había en el iCloud del teléfono (ticket
//  `reverse-to-icloud-merges-prior-icloud-data-without-asking`, decisión A de Jürgen del 2026-10-15).
//
//  La vuelta monta el espejo de CloudKit sobre la zona del Apple ID, y el espejo baja todo lo que encuentra. En una
//  cuenta nacida en la nube esa zona no es suya: puede traer el corpus de otra cuenta de Yala que usó este iPhone, o el
//  de otro dispositivo con el mismo Apple ID. Medido en el QA del 15-oct: 25 movimientos de la cuenta + 9 gastos de
//  grupo de otra, y el aviso decía «No perderás nada». Desde aquí, antes de las confirmaciones se pregunta a iCloud y,
//  si hay algo ajeno, la persona elige: sumarlo o empezar sin ello.
//
//  **Desde el 2026-12-16 pregunta también la cuenta MIGRADA** (card YAL-26, opción A de Jürgen del 14-dic). Su zona es su
//  propio corpus, pero otro dispositivo con el mismo Apple ID puede haber seguido apuntando en su iCloud después de la
//  migración, y el espejo lo sumaría. La sonda solo cuenta lo que no tiene metadatos locales del espejo, y las filas
//  migradas los tienen: a una cuenta migrada solo le pregunta lo de otro dispositivo, con su texto propio (`Origin`).
//  Y una vuelta que se retoma días después vuelve a preguntar antes de montar el espejo (`beforeMount`).
//

import Foundation

enum ReverseICloudPriorDataLogic {

    /// Qué hace el botón «Volver a iCloud» antes de sus confirmaciones.
    enum Gate: Equatable {
        /// Nada que avisar: las confirmaciones de siempre.
        case proceed
        /// El iCloud tiene datos que el espejo sumaría: el aviso con la elección.
        case ask(ICloudForeignCorpus)
        /// No se pudo preguntar. La vuelta no empieza: seguir sería sumar sin avisar.
        case cannotCheck(String)
        /// No hay cuenta de iCloud a la que preguntar. Tampoco empieza: la vuelta se quedaría esperando a que la persona
        /// abra iCloud, y en ese momento el espejo bajaría lo que hubiera sin que nadie lo mirara.
        case needsICloud
    }

    /// El texto de un borrado de «Empezar sin ellos» que no terminó. **Solo culpa a la conexión si no había red**: el
    /// recorrido parado y cualquier otro fallo dicen que lo borrado se queda borrado y que el reintento sigue con lo que
    /// quede, que es verdad porque cada intento vuelve a leer la zona (QA guiado del 2026-10-19: el texto culpaba a la
    /// conexión de un corte por plazo).
    static func wipeFailureMessage(_ outcome: ForeignWipeOutcome) -> String {
        switch outcome {
        case .failed(_, network: true): return L10n.Storage.Revert.Prior.wipeFailed
        case .done, .stalled, .failed:  return L10n.Storage.Revert.Prior.wipeStopped
        }
    }

    /// De dónde viene lo que la pregunta encontró, para elegir el texto. **Las dos preguntan** (YAL-26): hasta el 16-dic
    /// solo la nacida en la nube, y una cuenta migrada sumaba sin avisar lo que otro dispositivo escribió en su iCloud.
    enum Origin: Equatable {
        /// Nacida en la nube: lo de iCloud puede ser de otra cuenta de Yala o de otro dispositivo.
        case bornCloud
        /// Migrada desde iCloud: lo que el espejo no conoce lo escribió otro dispositivo con el mismo Apple ID.
        case migrated

        /// `StorageModePersistence.isBornCloud` es una afirmación POSITIVA: su ausencia no lo es, y entonces es migrada.
        init(isBornCloud: Bool) {
            self = isBornCloud ? .bornCloud : .migrated
        }
    }

    /// La respuesta de iCloud → qué hace el botón.
    static func gate(_ check: ICloudForeignCorpusCheck) -> Gate {
        switch check {
        case .noAccount:
            return .needsICloud
        case .failed(let reason):
            return .cannotCheck(reason)
        case .measured(let corpus):
            return corpus.hasAnyData ? .ask(corpus) : .proceed
        }
    }

    /// Qué aviso sale cuando la pregunta previa no se pudo hacer. **Con el plazo sin avance de la revisión
    /// (`ICloudZoneScanEnd.stalledReason`) no se culpa a la conexión** (card dfja, lote N3): hasta ese día el texto decía
    /// «Puede ser la conexión» también cuando lo que venció fue la revisión, con la red bien. Cualquier otro motivo
    /// —un `CKError`, un registro que no se deja leer— conserva el texto de siempre, igual que la puerta privada del
    /// Welcome (`WelcomePrivateICloudGateLogic.wasStalled`).
    enum CheckFailedNotice: Equatable {
        /// No hay cuenta de iCloud a la que preguntar.
        case needsICloud
        /// La revisión dejó de avanzar.
        case stalled
        /// No se pudo preguntar por otra causa.
        case cannotCheck
    }

    /// El aviso de una pregunta que no se pudo hacer. `nil` para las respuestas que no son un fallo.
    static func checkFailedNotice(_ gate: Gate) -> CheckFailedNotice? {
        switch gate {
        case .needsICloud: return .needsICloud
        case .cannotCheck(let reason): return reason == ICloudZoneScanEnd.stalledReason ? .stalled : .cannotCheck
        case .proceed, .ask: return nil
        }
    }

    /// Título y cuerpo de cada aviso.
    static func checkFailedTitle(_ notice: CheckFailedNotice) -> String {
        switch notice {
        case .needsICloud: return L10n.Storage.Revert.Prior.noAccountTitle
        case .stalled: return L10n.Storage.Revert.Prior.stalledTitle
        case .cannotCheck: return L10n.Storage.Revert.Prior.checkFailedTitle
        }
    }

    static func checkFailedBody(_ notice: CheckFailedNotice) -> String {
        switch notice {
        case .needsICloud: return L10n.Storage.Revert.Prior.noAccountBody
        case .stalled: return L10n.Storage.Revert.Prior.stalledBody
        case .cannotCheck: return L10n.Storage.Revert.Prior.checkFailedBody
        }
    }

    /// Las cifras de lo que hay en tu iCloud, en el orden en que se leen (las usa la hoja de volver,
    /// `ReturnToICloudSheetLogic`). Vacío si ninguna casilla tiene nada que decir: el texto cae
    /// entonces a la versión sin cifras, que no promete números que no tiene.
    static func summaryParts(_ corpus: ICloudForeignCorpus) -> [String] {
        var parts: [String] = []
        if corpus.transactions > 0 {
            parts.append(corpus.truncated
                ? L10n.Welcome.PrivateICloud.foundAtLeast(corpus.transactions)
                : L10n.Welcome.Restore.foundTransactions(corpus.transactions))
        }
        if corpus.groupTransactions > 0 {
            parts.append(L10n.Storage.Revert.Prior.groupRecords(corpus.groupTransactions))
        }
        if corpus.accounts > 0 {
            parts.append(L10n.Welcome.Restore.foundAccounts(corpus.accounts))
        }
        if corpus.budgets > 0 {
            parts.append(L10n.Welcome.Restore.foundBudgets(corpus.budgets))
        }
        if parts.isEmpty && corpus.truncated {
            parts.append(L10n.Welcome.PrivateICloud.foundUnknownAmount)
        }
        return parts
    }

    // MARK: - Volver a preguntar antes de montar el espejo (YAL-26)

    /// La respuesta de la persona: cuándo contestó y cuántos registros ajenos había entonces en lo que eligió conservar
    /// (los sumados; 0 si no había nada o si los borró). Se guarda al empezar la vuelta y al contestar otra vez.
    struct Answer: Codable, Equatable {
        let answeredAt: Date
        let foreignTotal: Int
    }

    /// Pasado este rato desde la respuesta, la vuelta vuelve a mirar iCloud antes de montar el espejo. Un día: una vuelta
    /// seguida (minutos) no paga otra revisión de la zona, y una que se retoma días después sí la paga.
    static let reaskAfter: TimeInterval = 24 * 60 * 60

    /// ¿Hay que volver a mirar iCloud antes de montar? Sin respuesta guardada, sí: la vuelta la empezó un build que no
    /// preguntaba a una cuenta migrada, o se perdió el apunte.
    static func probesAgainBeforeMount(answer: Answer?, now: Date) -> Bool {
        guard let answer else { return true }
        return now.timeIntervalSince(answer.answeredAt) >= reaskAfter
    }

    /// Cuántos registros ajenos hay, sumando las casillas. Con el tope, «al menos» esos.
    static func foreignTotal(_ corpus: ICloudForeignCorpus) -> Int {
        corpus.transactions + corpus.groupTransactions + corpus.accounts + corpus.budgets + corpus.otherRecords
    }

    /// Qué hace la vuelta al llegar al montaje del espejo.
    enum BeforeMount: Equatable {
        /// Nada nuevo: monta, y apunta esta revisión como la última respuesta (con el total que ya estaba aceptado).
        case proceed(foreignTotal: Int)
        /// Hay más registros ajenos que los que la persona aceptó: no monta hasta que conteste.
        case ask(ICloudForeignCorpus)
        /// No se pudo mirar: no monta todavía. Montar sería sumar sin avisar; la espera tiene el techo de la etapa.
        case wait
    }

    /// **Solo pregunta si creció lo ajeno.** En una cuenta nacida en la nube que eligió sumar, lo sumado sigue sin
    /// metadatos del espejo hasta montar y la sonda lo vuelve a contar: preguntar por eso otra vez sería repetir la
    /// pregunta que ya contestó. **Con el tope de la búsqueda, el crecimiento no se puede medir**: el total dice dónde
    /// paró el recorrido, no cuánto hay, así que pregunta siempre (contestar apunta la hora y el día siguiente no vuelve
    /// a mirar).
    static func beforeMount(_ check: ICloudForeignCorpusCheck, answer: Answer?) -> BeforeMount {
        switch check {
        case .noAccount, .failed:
            return .wait
        case .measured(let corpus):
            let accepted = answer?.foreignTotal ?? 0
            let total = foreignTotal(corpus)
            guard corpus.hasAnyData, total > accepted || corpus.truncated else {
                return .proceed(foreignTotal: accepted)
            }
            return .ask(corpus)
        }
    }

    /// La única fase en la que la vuelta se para a preguntar: antes de congelar la cuenta y montar el espejo.
    static func reaskApplies(in phase: MigrationPhase) -> Bool { phase == .reverseFreezeBackend }

    /// La pregunta que la pantalla puede enseñar: la pendiente, solo si la vuelta sigue parada en ella.
    static func liveReask(_ pending: ICloudForeignCorpus?, phase: MigrationPhase) -> ICloudForeignCorpus? {
        reaskApplies(in: phase) ? pending : nil
    }
}

/// Dónde se guarda la última respuesta a la pregunta de la vuelta. En el `UserDefaults` del teléfono: describe la vuelta
/// en curso de ESTE teléfono, no se sincroniza.
struct ReverseICloudPriorAnswerStore {
    static let key = "cloud.reverse.icloudPriorAnswer"
    var defaults: UserDefaults = .standard

    func read() -> ReverseICloudPriorDataLogic.Answer? {
        guard let data = defaults.data(forKey: Self.key) else { return nil }
        do {
            return try JSONDecoder().decode(ReverseICloudPriorDataLogic.Answer.self, from: data)
        } catch {
            #if DEBUG
            print("ReverseICloudPriorAnswerStore: Error: \(error)")
            #endif
            return nil
        }
    }

    func write(_ answer: ReverseICloudPriorDataLogic.Answer) {
        do {
            defaults.set(try JSONEncoder().encode(answer), forKey: Self.key)
        } catch {
            #if DEBUG
            print("ReverseICloudPriorAnswerStore: Error: \(error)")
            #endif
        }
    }
}
