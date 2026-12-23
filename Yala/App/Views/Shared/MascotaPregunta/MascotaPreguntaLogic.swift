//
//  MascotaPreguntaLogic.swift
//  Yala
//
//  Lo que decide la pieza «La Gota pregunta» (card YAL-726), sin vista: por qué paso va, qué cara lleva la Gota, cómo se
//  mueve y cuándo la pregunta va sola. La usan la bienvenida, Primeros pasos, los asistentes «Nuevo…» y los guiados del
//  chat.
//

import SwiftUI

/// Por qué pregunta va. `indice` empieza en 0; `terminado` es la pantalla final, con todo hecho.
struct MascotaPreguntaAvance: Equatable, Sendable {
    let indice: Int
    let total: Int
    let terminado: Bool

    init(indice: Int, total: Int, terminado: Bool = false) {
        self.total = max(total, 1)
        self.indice = min(max(indice, 0), max(total, 1) - 1)
        self.terminado = terminado
    }

    /// El número que se lee: «2 de 4».
    var actual: Int { terminado ? total : indice + 1 }

    /// Los tramos en color: los hechos y el de la pregunta actual.
    func lleno(_ tramo: Int) -> Bool { terminado || tramo <= indice }
}

/// En qué momento de la conversación está la Gota.
enum MascotaPreguntaMomento: Equatable, Sendable {
    /// Pregunta, con cara curiosa.
    case pregunta
    /// El resumen antes de crear: propone.
    case resumen
    /// Ya está creado: celebra.
    case logrado

    var estado: MascotaEstado {
        switch self {
        case .pregunta: .ayuda
        case .resumen: .propone
        case .logrado: .loHizo
        }
    }

    /// Cuánto se mueve; después se queda quieta.
    var duracion: Double {
        self == .logrado ? MascotaPose.ciclo : MascotaPose.duracionSaludo
    }

    /// La pose `t` segundos después de aparecer. `nil` es la quieta («Reducir movimiento» o ya terminó de moverse).
    func pose(segundo t: Double?) -> MascotaPose {
        var pose = MascotaPose.quieta(estado)
        if let t, t >= 0, t < duracion {
            pose = self == .logrado ? MascotaPose.en(estado, segundo: t) : MascotaPose.saludo(segundo: t)
        }
        // La tarjeta del «?» es del (i) de ayuda: aquí la pregunta ya está en el globo y solo se quiere la cara.
        if self == .pregunta { pose.objetoOpacidad = 0 }
        return pose
    }
}

enum MascotaPreguntaLogic {
    /// La Gota que pregunta. Pasa del tope de 64 pt de una pantalla de uso (`MascotaReglas.topeEnUso`) a propósito: es
    /// quien lleva la conversación, no un avatar. Por eso va con el contexto de bienvenida, que no topa.
    static let lado: CGFloat = 72
    /// La que celebra dentro del chat, al lado de lo creado.
    static let ladoExito: CGFloat = 88
    /// La que celebra sola en la pantalla final.
    static let ladoFinal: CGFloat = 180
    /// Lo que dura a la vista la celebración de un asistente «Nuevo…» antes de cerrarse sola.
    static let duracionCelebracion: Double = MascotaPose.duracionSaludo

    /// ¿Se ve la Gota? Con la mascota apagada o con un tamaño de accesibilidad, la pregunta va sola y a todo el ancho.
    static func seVe(muestraMascota: Bool, tipoDeLetra: DynamicTypeSize) -> Bool {
        muestraMascota && !tipoDeLetra.isAccessibilitySize
    }
}
