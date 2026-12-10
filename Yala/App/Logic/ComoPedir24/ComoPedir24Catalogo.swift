//
//  ComoPedir24Catalogo.swift
//  Yala
//
//  «Cómo pedirle cosas a Yala IA» (tutoriales 2.4, parte 3; opción G1 elegida por Jürgen el 8-dic, t2320u): una hoja con
//  tres pestañas, Anotar · Preguntar · Crear. Cada una trae «Así funciona mejor», ejemplos que se tocan, y «Mejor evita»,
//  cada uno con su porqué. Los ejemplos son los de la maqueta (`docs/propuestas/tutoriales-2-4/`, `EX`).
//
//  Aquí vive lo que no se pinta: el catálogo, qué pasa al tocar un ejemplo según desde dónde se abrió la hoja y con qué
//  plan, y el estado de la fila de la biblioteca. La hoja está en `Views/Chat/ComoPedir24/`.
//

import Foundation

/// Una pestaña de la hoja.
enum ComoPedir24Pestana: String, CaseIterable, Identifiable, Hashable, Sendable {
    case anotar
    case preguntar
    case crear

    var id: String { rawValue }
}

/// Un ejemplo de la hoja: lo que se escribe y, si lo tiene, por qué funciona (o por qué no).
struct ComoPedir24Ejemplo: Identifiable, Equatable, Sendable {
    /// `anotar.good.1`, `crear.avoid.1`…: la clave de su texto y el sufijo de su id de XCUITest.
    let id: String
    let texto: String
    let porQue: String?
}

/// Desde dónde se abrió la hoja.
enum ComoPedir24Origen: Equatable, Sendable {
    /// El «?» del chat de Yala IA: el ejemplo se escribe en el campo de abajo.
    case chat
    /// La fila «Cómo pedirle cosas a Yala IA» de «Aprende Yala»: el ejemplo abre Yala IA con él escrito.
    case biblioteca
}

/// Qué hace tocar un ejemplo. Nunca se envía solo: la persona lo cambia y lo envía ella.
enum ComoPedir24AlTocar: Equatable, Sendable {
    /// Dentro del chat: se escribe en el campo, con el teclado abierto.
    case escribirEnElCampo
    /// Desde la biblioteca, con Pro, la presentación vista y el permiso dado: se abre el chat con el ejemplo escrito.
    case abrirChatConElTexto
    /// Desde la biblioteca, con Pro pero sin el permiso de datos (lo retiró en Privacidad): se pide antes, como en el
    /// botón de Yala IA del Panel.
    case pedirPermiso
    /// Desde la biblioteca, con Pro y sin haber visto la presentación de Yala IA: se enseña antes, como en el Panel.
    case presentarYalaIA
    /// Sin Pro: la hoja se lee igual y enviar abre la oferta de Pro (criterio del ticket).
    case ofrecerPro
}

enum ComoPedir24Catalogo {
    /// Cuántos ejemplos trae cada lista, en el orden de la maqueta.
    static func cuantosBuenos(_ pestana: ComoPedir24Pestana) -> Int { 4 }

    static func cuantosEvita(_ pestana: ComoPedir24Pestana) -> Int {
        switch pestana {
        case .anotar: 3
        case .preguntar: 2
        case .crear: 1
        }
    }

    /// Solo los ejemplos de Anotar explican por qué funcionan; los de Preguntar y Crear se entienden solos (maqueta).
    static func buenosLlevanPorQue(_ pestana: ComoPedir24Pestana) -> Bool { pestana == .anotar }

    static func buenos(_ pestana: ComoPedir24Pestana) -> [ComoPedir24Ejemplo] {
        (1...cuantosBuenos(pestana)).map { n in
            let base = "\(pestana.rawValue).good.\(n)"
            return ComoPedir24Ejemplo(
                id: base,
                texto: L10n.ComoPedir24.s("\(base).text"),
                porQue: buenosLlevanPorQue(pestana) ? L10n.ComoPedir24.s("\(base).why") : nil)
        }
    }

    static func evita(_ pestana: ComoPedir24Pestana) -> [ComoPedir24Ejemplo] {
        (1...cuantosEvita(pestana)).map { n in
            let base = "\(pestana.rawValue).avoid.\(n)"
            return ComoPedir24Ejemplo(
                id: base, texto: L10n.ComoPedir24.s("\(base).text"), porQue: L10n.ComoPedir24.s("\(base).why"))
        }
    }

    /// Las claves de los ejemplos (sin el prefijo de la tabla), para la paridad de los 16 idiomas.
    static var clavesDeEjemplos: [String] {
        ComoPedir24Pestana.allCases.flatMap { p -> [String] in
            let buenos = (1...cuantosBuenos(p)).flatMap { n -> [String] in
                let base = "\(p.rawValue).good.\(n)"
                return buenosLlevanPorQue(p) ? ["\(base).text", "\(base).why"] : ["\(base).text"]
            }
            let evita = (1...cuantosEvita(p)).flatMap { n in
                ["\(p.rawValue).avoid.\(n).text", "\(p.rawValue).avoid.\(n).why"]
            }
            return buenos + evita
        }
    }

    // MARK: - Al tocar un ejemplo

    /// Lo que hace tocar un ejemplo de «Así funciona mejor». Los de «Mejor evita» no se tocan.
    ///
    /// Dentro del chat no se mira Pro: el chat solo se abre con Pro, y en la prueba de cortesía de Primeros pasos la hoja
    /// no sale. Desde la biblioteca se sigue el mismo orden que el botón de Yala IA de Registros
    /// (`RecordsStandaloneView.startChat`): Pro, presentación, permiso y chat.
    static func alTocar(
        origen: ComoPedir24Origen, tienePro: Bool, permisoAceptado: Bool, presentacionVista: Bool
    ) -> ComoPedir24AlTocar {
        switch origen {
        case .chat:
            return .escribirEnElCampo
        case .biblioteca:
            guard tienePro else { return .ofrecerPro }
            switch YalaAIOnboardingLogic.nextScreen(consentAccepted: permisoAceptado, onboardingShown: presentacionVista) {
            case .onboarding: return .presentarYalaIA
            case .consent: return .pedirPermiso
            case .chat: return .abrirChatConElTexto
            }
        }
    }

    // MARK: - La fila de la biblioteca

    /// La fila «Cómo pedirle cosas a Yala IA» de «Aprende Yala». La parte 1 la dejó en «Pronto» (`Tutorial24.modo`); desde
    /// esta parte abre la hoja, así que dice «Nuevo» hasta que los datos prueben que la usó («Hecho», con los borradores de
    /// Yala IA, `Tutorial24Logica.estaHecho`).
    static func estadoDeLaFila(_ base: Tutorial24Estado) -> Tutorial24Estado {
        base == .pronto ? .nuevo : base
    }

    /// La hoja abre siempre en Anotar: es lo primero que la persona hace con Yala IA.
    static let pestanaInicial: ComoPedir24Pestana = .anotar
}
