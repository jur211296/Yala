//
//  MascotaPreguntaCableadoTests.swift
//  YalaTests
//
//  Los marcos que preguntan usan la misma pieza (card YAL-726): la bienvenida, Primeros pasos, los asistentes «Nuevo…» y
//  las tres tarjetas del chat; la tarjeta de lo que se crea va a la vista en todas las preguntas y la Gota celebra al
//  final.
//

import Foundation
import Testing

@Suite("La Gota pregunta · cableado")
struct MascotaPreguntaCableadoTests {

    private static let marcos = [
        "Onboarding/WelcomeConversationView.swift",
        "Onboarding/PrimerosPasos/TutorialQuestionPieces.swift",
        "Onboarding/PrimerosPasos/FirstAccountFlowView.swift",
        "Shared/AsistenteCreacion/AsistenteCreacionView.swift",
    ]
    private static let chat = [
        "Chat/Guiados/ChatGuidedFlowCard.swift",
        "Chat/Guiados/ChatGuidedCreateFlowCard.swift",
        "Chat/Guiados/ChatGuidedGroupFlowCard.swift",
    ]
    private static let asistentes = [
        "Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift",
        "Accounts/AsistenteCuenta/AsistenteCuentaView.swift",
        "Groups/AsistenteGrupo/AsistenteGrupoView.swift",
        "Favorites/AsistenteFavorito/AsistenteFavoritoView.swift",
        "Planning/AsistentePagoPlanificado/AsistentePagoPlanificadoView.swift",
    ]

    @Test(arguments: marcos)
    func losMarcos_preguntanConLaGotaYCelebran(_ ruta: String) throws {
        let codigo = try MascotaPreguntaFuente.codigo(ruta)
        #expect(codigo.contains("MascotaPregunta("), "\(ruta) no pregunta con la pieza común")
        #expect(codigo.contains("MascotaPreguntaFinal("), "\(ruta) no celebra al final")
        #expect(codigo.contains("MascotaPreguntaAvance("), "\(ruta) no enseña por qué pregunta va")
    }

    @Test(arguments: chat)
    func elChat_preguntaConLaGotaYSinLaCajaConBorde(_ ruta: String) throws {
        let codigo = try MascotaPreguntaFuente.codigo(ruta)
        #expect(codigo.contains("sitio: .ia, momento: state.step == .confirm ? .resumen : .pregunta"), "\(ruta)")
        #expect(codigo.contains("MascotaPreguntaTira("), "\(ruta) no enseña lo que se crea con sus tramos")
        #expect(!codigo.contains(".strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)"), "\(ruta) volvió a la caja")
        #expect(codigo.contains("entrada: state.history.isEmpty ? intro : []"), "la frase de entrada, solo en la primera")
    }

    @Test func elChat_celebraAlCrear_yNoRepiteLaGota() throws {
        let tarjeta = try MascotaPreguntaFuente.codigo(Self.chat[0])
        #expect(tarjeta.contains("MascotaPreguntaGlobo(momento: .logrado, lado: MascotaPreguntaLogic.ladoExito"))
        let burbuja = try MascotaPreguntaFuente.codigo("Chat/ChatMessageBubble.swift")
        #expect(burbuja.contains("if !guidedSpeaksInItsBubble {"), "la firma y la Gota que pregunta salen a la vez")
        #expect(burbuja.contains("intro: guidedSpeaksInItsBubble ? ChatBubbleText.paragraphs(of: message.text) : []"))
    }

    @Test(arguments: asistentes)
    func cadaAsistente_tieneSuTarjetaYCelebraAlCrear(_ ruta: String) throws {
        let codigo = try MascotaPreguntaFuente.codigo(ruta)
        #expect(codigo.contains("private var tarjeta: some View"), "\(ruta) no enseña lo que se crea")
        #expect(codigo.contains("celebracion: estado.navegador.creado ?"), "\(ruta)")
        #expect(codigo.contains("estado.navegador.terminar()"), "\(ruta) cierra sin celebrar")
    }

    @Test func primerosPasos_noEscondeLaTarjeta() throws {
        let presupuesto = try MascotaPreguntaFuente.codigo("Onboarding/PrimerosPasos/FirstBudgetFlowView.swift")
        #expect(!presupuesto.contains("if step != .categories && step != .subcategories {"))
        let pago = try MascotaPreguntaFuente.codigo("Onboarding/PrimerosPasos/FirstScheduledPaymentFlowView.swift")
        #expect(!pago.contains("if step != .kind || !draft.name.isEmpty {"))
        let cuenta = try MascotaPreguntaFuente.codigo("Onboarding/PrimerosPasos/FirstAccountFlowView.swift")
        #expect(!cuenta.contains("if !(showsHelper && focusedField != nil)"))
    }

    @Test func lasOpciones_sonLaMismaFila() throws {
        for ruta in ["Onboarding/WelcomeConversationView.swift",
                     "Onboarding/PrimerosPasos/TutorialQuestionPieces.swift",
                     "Onboarding/PrimerosPasos/FirstAccountFlowView.swift",
                     "Shared/AsistenteCreacion/AsistenteCreacionPiezas.swift"] {
            #expect(try MascotaPreguntaFuente.codigo(ruta).contains("MascotaPreguntaOpcion("), "\(ruta)")
        }
    }

    @Test func alCrear_elAsistenteNoOfreceCrearOtraVez() throws {
        let marco = try MascotaPreguntaFuente.codigo(Self.marcos[3])
        #expect(marco.contains("if !celebra { botones }"))
        #expect(marco.contains("onSheetDismissAttempt(isActive: tieneRespuestas && celebracion == nil)"))
        #expect(marco.contains(".task(id: celebracion) { await cerrarAlCelebrar() }"))
    }

    /// `money` ya antepone el «≈» de un monto estimado: escribirlo otra vez en la tira daba «≈ ≈ S/ 80.00».
    @Test func enElChat_elMontoEstimadoLlevaUnaSolaMarca() throws {
        let chat = try MascotaPreguntaFuente.codigo("Chat/Guiados/ChatGuidedFlowCard.swift")
        #expect(chat.contains("cifra: answers.amount.map(money),"))
        #expect(!chat.contains("\"≈"))
    }
}
