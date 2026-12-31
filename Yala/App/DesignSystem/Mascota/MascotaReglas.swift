//
//  MascotaReglas.swift
//  Yala
//
//  Las reglas de uso de la Gota que no dependen de la pantalla: tamaños, el tope de 64 pt, cuándo se esconde con texto
//  grande, dónde se apaga y cuántas pueden moverse a la vez. COMPARTIBLE CON YalaWidgets: solo SwiftUI.
//
//  Lo que estas reglas NO pueden comprobar y queda en cada pieza: nunca encima de un importe, del teclado ni de
//  «Guardar»; con «Ocultar montos», ninguna cifra en lo que diga la mascota; sin vidrio dentro de listas que se
//  desplazan (la Gota no lleva vidrio: si va dentro de un control del contenido, ese control usa `contentControlFill`).
//

import SwiftUI

/// Los tamaños de la Gota, en puntos (lado del cuadro).
enum MascotaLado {
    /// Avatar junto a burbujas, filas y títulos.
    static let chico: CGFloat = 28
    /// Vacíos, errores y avisos dentro de una pantalla de uso.
    static let mediano: CGFloat = 56
    /// Bienvenida y vacíos de pantalla completa. Solo con `.mascotaContexto(.bienvenida)`: en una pantalla de uso se
    /// topa en 64.
    static let grande: CGFloat = 96
}

/// Dónde está la mascota, para el tope de tamaño.
enum MascotaContexto: Sendable {
    /// Una pantalla donde la persona trabaja (Panel, Registros, el chat, una hoja). Tope de 64 pt.
    case uso
    /// La bienvenida, Primeros pasos o un vacío a pantalla completa. Sin tope.
    case bienvenida
}

extension EnvironmentValues {
    /// Lo pone quien monta la pantalla con `.mascotaContexto(_:)`. Por defecto, `.uso`: lo seguro es topar.
    @Entry var mascotaContexto: MascotaContexto = .uso
}

extension View {
    /// Marca la pantalla como bienvenida o como pantalla de uso para las mascotas que contenga.
    func mascotaContexto(_ contexto: MascotaContexto) -> some View {
        environment(\.mascotaContexto, contexto)
    }
}

/// Los sitios de la app donde sale la mascota, para el interruptor. Cada pieza pasa el suyo a
/// `AppPreferences.muestraMascota(en:)`.
enum MascotaSitio: CaseIterable, Sendable {
    /// Pantallas vacías, carga lenta y errores. Se apaga con su interruptor.
    case vaciosErroresCarga
    /// Presupuestos (cerca y pasados), estadísticas e hitos. Se apaga con su interruptor.
    case presupuestosHitos
    /// Grupos: empezar, invitar, saldos y «Cuentas claras». Se apaga con su interruptor.
    case grupos
    /// La IA misma: chat, voz, borradores, «pensando», «lo hizo». Solo la apaga la preferencia maestra.
    case ia
    /// El (i) de ayuda de toda la app. Solo la maestra.
    case ayuda
    /// Bienvenida, Primeros pasos y primer registro. Solo la maestra.
    case bienvenida
    /// La oferta y las funciones Pro. Solo la maestra.
    case pro
    /// Permiso de avisos, cabecera de tutoriales y Live Activities. Solo la maestra.
    case avisosTutoriales

    /// Si este sitio tiene interruptor propio además del maestro.
    var tieneInterruptorPropio: Bool {
        switch self {
        case .vaciosErroresCarga, .presupuestosHitos, .grupos: return true
        case .ia, .ayuda, .bienvenida, .pro, .avisosTutoriales: return false
        }
    }
}

enum MascotaReglas {
    /// «La mascota no pasa de 64 pt en pantallas de uso».
    static let topeEnUso: CGFloat = 64

    /// Cuántas mascotas pueden moverse a la vez en una pantalla: una. Las demás, quietas (`animada: false`, o
    /// `.mascotaSinAnimar()` en la lista o la pantalla que las contiene).
    ///
    /// Medido en el iPhone 14 (iOS 27.2.1, Debug-Dev, arnés `-mascota-arnes`, 15-dic-2026): ningún caso perdió cuadros
    /// (60 por segundo, peor cuadro 17 ms en todos), pero cada mascota animada cuesta ~2 % de CPU mientras se ve.
    /// 1 animada: 8 % del proceso. 11 animadas en una lista quieta: 21–22 %; desplazándola: 42–50 %. La misma lista con
    /// 1 animada: 2 % quieta y 31–35 % desplazándola (el desplazamiento solo ya cuesta eso). Repintar a 60 en vez de 30
    /// duplica el gasto (11 animadas quietas: 42–43 %). Por batería, no por fluidez: una sola se mueve.
    static let animadasALaVez = 1

    /// Los segundos sin tocar la pantalla tras los que la Gota viva del «+» se duerme (Jürgen, 30-dic-2026). Cada dibujo
    /// suyo, por chico que sea, obliga a recomponer la pantalla: con el Panel quieto gastaba el 13,5 % del procesador de un
    /// iPhone 14, y sin ella, el 0,8 %.
    nonisolated static let sinToquesParaDormir: TimeInterval = 10

    /// ¿Se muestra la mascota en este sitio? La función pura detrás de `AppPreferences.muestraMascota(en:)`.
    static func muestra(
        en sitio: MascotaSitio,
        maestra: Bool,
        vaciosErroresCarga: Bool,
        presupuestosHitos: Bool,
        grupos: Bool
    ) -> Bool {
        guard maestra else { return false }
        switch sitio {
        case .vaciosErroresCarga: return vaciosErroresCarga
        case .presupuestosHitos: return presupuestosHitos
        case .grupos: return grupos
        case .ia, .ayuda, .bienvenida, .pro, .avisosTutoriales: return true
        }
    }

    /// El tamaño de la letra del cuerpo (`.body`) en cada tamaño de texto, sobre los 17 pt de fábrica. La tabla de
    /// Apple para iOS (Human Interface Guidelines, «Dynamic Type sizes»).
    static func factorDeTexto(_ tamano: DynamicTypeSize) -> CGFloat {
        let puntos: CGFloat
        switch tamano {
        case .xSmall: puntos = 14
        case .small: puntos = 15
        case .medium: puntos = 16
        case .large: puntos = 17
        case .xLarge: puntos = 19
        case .xxLarge: puntos = 21
        case .xxxLarge: puntos = 23
        case .accessibility1: puntos = 28
        case .accessibility2: puntos = 33
        case .accessibility3: puntos = 40
        case .accessibility4: puntos = 47
        case .accessibility5: puntos = 53
        @unknown default: puntos = 17
        }
        return puntos / 17
    }

    /// El lado con que se pinta la mascota, o `nil` si se esconde.
    ///
    /// - En `.uso` crece con el texto (para seguir proporcionada a su burbuja o su fila) y se topa en 64 pt. Con un tamaño
    ///   de accesibilidad, si para seguir proporcionada necesitaría más de 64 pt, **se esconde**: el texto manda.
    /// - En `.bienvenida` no crece con el texto ni se topa: es la ilustración de la pantalla.
    /// - `creceConTexto: false` (el (i), que vive en un círculo de tamaño fijo) devuelve siempre `base`.
    static func ladoVisible(base: CGFloat, contexto: MascotaContexto, tipoDeLetra: DynamicTypeSize, creceConTexto: Bool = true) -> CGFloat? {
        guard creceConTexto else { return base }
        switch contexto {
        case .bienvenida:
            return base
        case .uso:
            let necesita = min(base, topeEnUso) * factorDeTexto(tipoDeLetra)
            if tipoDeLetra.isAccessibilitySize, necesita > topeEnUso { return nil }
            return min(necesita, topeEnUso)
        }
    }
}
