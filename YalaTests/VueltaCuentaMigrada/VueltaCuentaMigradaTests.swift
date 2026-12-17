//
//  VueltaCuentaMigradaTests.swift
//  YalaTests / VueltaCuentaMigrada
//
//  Card YAL-26, opción A de Jürgen del 14-dic-2026: la vuelta a iCloud de una cuenta MIGRADA pregunta solo si iCloud
//  tiene registros que este teléfono no conoce (lo que escribió otro dispositivo con el mismo Apple ID), con su texto
//  propio, y vuelve a preguntar antes de montar el espejo si la vuelta se retomó días después. «Empezar sin ellos» nunca
//  borra nada sin que la persona lo elija.
//

import Foundation
import Testing

@testable import Yala

@Suite("Vuelta a iCloud de una cuenta migrada · pregunta y re-pregunta (YAL-26)")
@MainActor
struct VueltaCuentaMigradaTests {

    private let ahora = Date(timeIntervalSince1970: 1_797_000_000)   // fecha fija: el reloj no entra

    private func ajenos(_ registros: Int, cuentas: Int = 0, truncado: Bool = false) -> ICloudForeignCorpus {
        ICloudForeignCorpus(transactions: registros, groupTransactions: 0, accounts: cuentas, budgets: 0,
                            otherRecords: 0, truncated: truncado, fieldsUnread: false)
    }

    // MARK: - La pregunta al tocar «Volver a tu iCloud»

    @Test("sin registros de otro dispositivo, la cuenta migrada no pregunta")
    func sinAjenos_noPregunta() {
        #expect(ReverseICloudPriorDataLogic.gate(.measured(.empty)) == .proceed)
    }

    @Test("con registros de otro dispositivo, pregunta, y el texto habla de ese dispositivo")
    func conAjenos_preguntaConTextoPropio() {
        let corpus = ajenos(5, cuentas: 1)
        #expect(ReverseICloudPriorDataLogic.gate(.measured(corpus)) == .ask(corpus))
        let migrada = ReturnToICloudSheetLogic.priorBody(corpus, origin: .migrated)
        let nacida = ReturnToICloudSheetLogic.priorBody(corpus, origin: .bornCloud)
        #expect(migrada != nacida)
        #expect(migrada.contains(ReverseICloudPriorDataLogic.summaryParts(corpus).joined(separator: ", ")))
        #expect(ReturnToICloudSheetLogic.discardDetail(.migrated) == VueltaCuentaMigradaText.discardDetail)
        #expect(ReturnToICloudSheetLogic.confirmLine(.discardPrior, priorData: corpus, origin: .migrated)
                == VueltaCuentaMigradaText.confirmDiscard(ReverseICloudPriorDataLogic.summaryParts(corpus)
                    .joined(separator: ", ")))
    }

    @Test("sin respuesta de iCloud, tampoco empieza: seguir sería sumar sin avisar")
    func sinRespuesta_noEmpieza() {
        #expect(ReverseICloudPriorDataLogic.gate(.failed("red")) == .cannotCheck("red"))
        #expect(ReverseICloudPriorDataLogic.gate(.noAccount) == .needsICloud)
    }

    // MARK: - Antes de montar el espejo

    @Test("una vuelta seguida no vuelve a mirar iCloud; una retomada al día siguiente, sí")
    func reMiraSoloSiPasoUnDia() {
        let respuesta = ReverseICloudPriorDataLogic.Answer(answeredAt: ahora, foreignTotal: 0)
        #expect(!ReverseICloudPriorDataLogic.probesAgainBeforeMount(answer: respuesta,
                                                                    now: ahora.addingTimeInterval(10 * 60)))
        #expect(!ReverseICloudPriorDataLogic.probesAgainBeforeMount(
            answer: respuesta, now: ahora.addingTimeInterval(ReverseICloudPriorDataLogic.reaskAfter - 1)))
        #expect(ReverseICloudPriorDataLogic.probesAgainBeforeMount(
            answer: respuesta, now: ahora.addingTimeInterval(ReverseICloudPriorDataLogic.reaskAfter)))
        #expect(ReverseICloudPriorDataLogic.probesAgainBeforeMount(
            answer: respuesta, now: ahora.addingTimeInterval(3 * 24 * 60 * 60)))
    }

    @Test("sin respuesta guardada (vuelta empezada por un build anterior), vuelve a mirar")
    func sinRespuestaGuardada_reMira() {
        #expect(ReverseICloudPriorDataLogic.probesAgainBeforeMount(answer: nil, now: ahora))
    }

    @Test("retomada días después: otro dispositivo escribió en el medio → pregunta antes de montar")
    func retomadaDiasDespues_conAjenosNuevos_pregunta() {
        let respuesta = ReverseICloudPriorDataLogic.Answer(answeredAt: ahora, foreignTotal: 0)
        let corpus = ajenos(4)
        #expect(ReverseICloudPriorDataLogic.beforeMount(.measured(corpus), answer: respuesta) == .ask(corpus))
    }

    @Test("retomada días después sin nada nuevo → monta y conserva lo aceptado")
    func retomadaDiasDespues_sinNada_monta() {
        let respuesta = ReverseICloudPriorDataLogic.Answer(answeredAt: ahora, foreignTotal: 0)
        #expect(ReverseICloudPriorDataLogic.beforeMount(.measured(.empty), answer: respuesta)
                == .proceed(foreignTotal: 0))
    }

    @Test("quien eligió sumar no vuelve a oír la misma pregunta; solo si creció lo ajeno")
    func eligioSumar_soloPreguntaSiCrecio() {
        let respuesta = ReverseICloudPriorDataLogic.Answer(answeredAt: ahora, foreignTotal: 6)
        #expect(ReverseICloudPriorDataLogic.beforeMount(.measured(ajenos(5, cuentas: 1)), answer: respuesta)
                == .proceed(foreignTotal: 6))
        let mas = ajenos(7, cuentas: 1)
        #expect(ReverseICloudPriorDataLogic.beforeMount(.measured(mas), answer: respuesta) == .ask(mas))
    }

    @Test("con el tope de la sonda y nada aceptado, pregunta aunque las cifras sean cero")
    func tope_sinAceptado_pregunta() {
        let corpus = ajenos(0, truncado: true)
        #expect(ReverseICloudPriorDataLogic.beforeMount(.measured(corpus), answer: nil) == .ask(corpus))
    }

    @Test("con el tope de la búsqueda y algo ya aceptado, vuelve a preguntar: el total no mide lo que hay")
    func tope_conAceptado_pregunta() {
        let respuesta = ReverseICloudPriorDataLogic.Answer(answeredAt: ahora, foreignTotal: 20_150)
        let corpus = ajenos(20_000, truncado: true)
        #expect(ReverseICloudPriorDataLogic.beforeMount(.measured(corpus), answer: respuesta) == .ask(corpus))
        // Control: el mismo total sin tope no pregunta (no creció).
        let sinTope = ajenos(20_000)
        #expect(ReverseICloudPriorDataLogic.beforeMount(.measured(sinTope), answer: respuesta) == .proceed(foreignTotal: 20_150))
    }

    @Test("sin respuesta de iCloud antes de montar, espera: no monta ni borra")
    func sinRespuestaAntesDeMontar_espera() {
        let respuesta = ReverseICloudPriorDataLogic.Answer(answeredAt: ahora, foreignTotal: 0)
        #expect(ReverseICloudPriorDataLogic.beforeMount(.failed("red"), answer: respuesta) == .wait)
        #expect(ReverseICloudPriorDataLogic.beforeMount(.noAccount, answer: respuesta) == .wait)
    }

    // MARK: - La pregunta caduca con la vuelta (barrido de la build 5)

    @Test("la pregunta solo vive mientras la vuelta espera a montar: cancelada o salida, desaparece")
    func rePregunta_soloConLaVueltaParadaAhi() {
        let corpus = ajenos(4)
        #expect(ReverseICloudPriorDataLogic.liveReask(corpus, phase: .reverseFreezeBackend) == corpus)
        for phase in [MigrationPhase.done, .notStarted, .reverseClaimLeader, .reverseDrainAll, .reverseVerify,
                      .reverseUpload] {
            #expect(ReverseICloudPriorDataLogic.liveReask(corpus, phase: phase) == nil, "\(phase)")
        }
        #expect(ReverseICloudPriorDataLogic.liveReask(nil, phase: .reverseFreezeBackend) == nil)
    }

    @Test("contestar relee el journal ANTES de borrar de iCloud, y la pantalla cierra la hoja si la vuelta salió")
    func cableado_noBorraSinVuelta() throws {
        let controller = try Self.source("Yala/Services/CloudSync/CloudMigrationController.swift")
        let inicio = try #require(controller.range(of: "func answerReverseReask(_ choice: ReturnToICloudChoice) async {"))
        let cuerpo = String(controller[inicio.upperBound...].prefix(2_400))
        let relee = try #require(cuerpo.range(of: "guard reverseStillAwaitsReask() else {"))
        let borra = try #require(cuerpo.range(of: "wipeForeignCorpusForReverse"))
        #expect(relee.lowerBound < borra.lowerBound, "se borra de iCloud sin comprobar que la vuelta siga en curso")
        #expect(controller.contains("return ReverseICloudPriorDataLogic.liveReask(pendingReaskCorpus, phase: journaledPhase)"))
        let view = try Self.source("Yala/App/Views/Settings/StorageSettingsView.swift")
        #expect(view.contains("if returnRequest?.isReask == true { returnRequest = nil }"))
        #expect(view.contains("if returnChoiceAnswersReask {"), "una respuesta a la re-pregunta no puede empezar otra vuelta")
    }

    // MARK: - El apunte de la respuesta

    @Test("la respuesta se guarda y se relee igual")
    func respuesta_idaYVuelta() throws {
        let suite = "VueltaCuentaMigradaTests.\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: suite))
        let store = ReverseICloudPriorAnswerStore(defaults: defaults)
        #expect(store.read() == nil)
        let respuesta = ReverseICloudPriorDataLogic.Answer(answeredAt: ahora, foreignTotal: 12)
        store.write(respuesta)
        #expect(store.read() == respuesta)
    }

    // MARK: - La hoja de la re-pregunta

    @Test("la re-pregunta empieza en la elección y sus botones dicen «seguir»")
    func rePregunta_textos() {
        #expect(ReturnToICloudSheetLogic.confirmTitle(isReask: true) == VueltaCuentaMigradaText.reaskConfirmTitle)
        #expect(ReturnToICloudSheetLogic.confirmTitle(isReask: false) == L10n.Storage.Revert.Sheet.confirmTitle)
        #expect(ReturnToICloudSheetLogic.confirmButton(.mergePrior, isReask: true)
                == VueltaCuentaMigradaText.reaskMergeButton)
        #expect(ReturnToICloudSheetLogic.confirmButton(.discardPrior, isReask: true)
                == VueltaCuentaMigradaText.reaskDiscardButton)
        #expect(ReturnToICloudSheetLogic.confirmButton(.discardPrior)
                == L10n.Storage.Revert.Sheet.confirmDiscardButton)
    }

    @Test("los 16 idiomas tienen las 10 claves de la tabla nueva")
    func tablaCompletaEn16Idiomas() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: root.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        let claves = ["title", "body", "bodyNoCount", "reaskNote", "discardDetail", "confirmDiscard",
                      "confirmDiscardNoCount", "reaskConfirmTitle", "reaskMergeButton", "reaskDiscardButton"]
        for idioma in idiomas {
            let url = root.appendingPathComponent(idioma).appendingPathComponent("VueltaCuentaMigrada.strings")
            let tabla = try #require(NSDictionary(contentsOf: url) as? [String: String], "\(idioma)")
            for clave in claves {
                let valor = try #require(tabla["vueltaCuentaMigrada.\(clave)"], "\(idioma) · \(clave)")
                #expect(!valor.isEmpty)
                #expect(valor.contains("%@") == ["body", "confirmDiscard"].contains(clave), "\(idioma) · \(clave)")
            }
        }
    }

    // MARK: - Cableado

    private static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("el runner consulta la re-pregunta antes de congelar y el controller se la da")
    func cableado_runnerYController() throws {
        let runner = try Self.source("Yala/Services/CloudSync/MigrationRunner.swift")
        let guardIdx = try #require(runner.range(of: "if let mayMount = reversePriorDataBeforeMount, !(await mayMount()) {"))
        let freezeIdx = try #require(runner.range(of: "switch await executor.freezeBackendForReverse()"))
        #expect(guardIdx.lowerBound < freezeIdx.lowerBound, "se pregunta antes de congelar la cuenta")
        let controller = try Self.source("Yala/Services/CloudSync/CloudMigrationController.swift")
        #expect(controller.contains("r.reversePriorDataBeforeMount = { [weak self] in"))
        #expect(controller.contains("return await self.reverseMayMountWithoutAsking()"))
        // «Empezar sin ellos» de la re-pregunta solo retoma si el borrado terminó.
        let answer = try #require(controller.range(of: "func answerReverseReask(_ choice: ReturnToICloudChoice) async {"))
        let tail = String(controller[answer.upperBound...].prefix(2_400))
        let fail = try #require(tail.range(of: "if let failure = outcome.canaryReason {"))
        let resume = try #require(tail.range(of: "await resume()"))
        #expect(fail.lowerBound < resume.lowerBound)
    }

    @Test("la respuesta se apunta ANTES de empezar la vuelta en los tres caminos, y fuera de `startReverse()`")
    func cableado_respuestaAntesDeEmpezar() throws {
        let controller = try Self.source("Yala/Services/CloudSync/CloudMigrationController.swift")
        func tramo(_ firma: String, _ largo: Int) throws -> String {
            let inicio = try #require(controller.range(of: firma))
            return String(controller[inicio.upperBound...].prefix(largo))
        }
        // Sin nada ajeno: la pregunta misma apunta «0 aceptados».
        let check = try tramo("func checkICloudBeforeReverse() async -> ReverseICloudPriorDataLogic.Gate? {", 1_400)
        #expect(check.contains("if case .proceed = gate { recordReverseAnswer(foreignTotal: 0) }"))
        // «Sumarlos» y «Empezar sin ellos»: la respuesta va antes de `await startReverse()`.
        for firma in ["func startReverseMergingICloudPriorData() async {",
                      "func startReverseDiscardingICloudPriorData() async {"] {
            let cuerpo = try tramo(firma, 4_000)
            let apunta = try #require(cuerpo.range(of: "recordReverseAnswer("), "\(firma)")
            let empieza = try #require(cuerpo.range(of: "await startReverse()"), "\(firma)")
            #expect(apunta.lowerBound < empieza.lowerBound, "\(firma)")
        }
        // `startReverse()` no la escribe: su cuerpo lo fijan las pruebas del journal.
        let start = try tramo("func startReverse() async {", 1_800)
        let finStart = start.range(of: "\n    }\n").map { String(start[..<$0.lowerBound]) } ?? start
        #expect(!finStart.contains("ReverseICloudPriorAnswerStore"))
    }
}
