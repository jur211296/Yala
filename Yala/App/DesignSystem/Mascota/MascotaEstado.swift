//
//  MascotaEstado.swift
//  Yala
//
//  La mascota «Yala IA» (la Gota): sus estados y sus caras. Pieza 1 de 11 de la construcción (card YAL-447, ticket
//  `tickets/backlog/2026-12-14-mascota-yala-construir.md`). Las formas, caras y estados salen de las maquetas finales
//  (`docs/propuestas/2026-12-14-mascota-yala-fiel/fuente/formas.py`, sección «Cómo se mueve» de su index.html).
//
//  COMPARTIBLE CON YalaWidgets: este fichero solo usa Foundation. No depende de `AppPreferences`, del tema ni de nada
//  que exista solo en la app (la Live Activity lo compila en otra pieza).
//

import Foundation

/// Lo que está haciendo la mascota. Cada pantalla elige uno; el componente pinta la cara, el gesto y el objeto que
/// lo acompaña. Son los 18 estados de «Cómo se mueve» de la tercera vuelta.
enum MascotaEstado: String, CaseIterable, Sendable {
    // Base
    /// Está a la vista y no pasa nada: respira.
    case reposo
    /// La primera vez que abres Yala.
    case bienvenida
    /// Al guardar tu primer registro: un papelito entra por la ranura.
    case primerRegistro
    /// Pantalla vacía o al tocar «?».
    case ayuda
    /// Antes del diálogo de permisos del sistema (avisos).
    case pidePermiso
    /// Un presupuesto pasa del 100 %. Sin rojo: la barra se desborda en ámbar y la cara es serena.
    case presupuestoPasado
    /// Falla algo que no depende de ti. No culpa a nadie.
    case error
    /// Copia o lee tus datos de la nube.
    case sincronizando
    /// Un hito: 30 días registrando, una meta cumplida.
    case hito
    // IA
    /// Mientras dictas un registro.
    case escucha
    /// Yala IA prepara una respuesta o lee un recibo.
    case pensando
    /// Yala IA tiene una propuesta para que la revises.
    case propone
    /// Guardas algo que preparó Yala IA (lleva la chispa).
    case loHizo
    /// Yala IA no responde o no entendió. Mismo dibujo que `error` (así en las maquetas): lo distingue el texto.
    case iaNoPudo
    // Pro
    /// En lo que es Pro: la oferta, las funciones Pro, tu plan.
    case insigniaPro
    // Grupos
    /// Al invitar a alguien a un grupo.
    case invita
    /// El resumen de saldos del grupo: cuenta sin tomar partido.
    case cuentaSinTomarPartido
    /// Cuando el grupo queda en cero.
    case cuentasClaras

    /// Las caras que alterna en un ciclo: la primera es la del gesto (la que se queda con «Reducir movimiento»), la
    /// segunda la de reposo de los extremos del ciclo. Copiado de `ESTADOS` en `formas.py`.
    var caras: [MascotaCara] {
        switch self {
        case .reposo, .cuentaSinTomarPartido: return [.reposo]
        case .bienvenida, .primerRegistro, .hito, .loHizo, .insigniaPro, .cuentasClaras: return [.feliz, .reposo]
        case .ayuda, .pidePermiso, .propone, .invita: return [.curioso, .reposo]
        case .presupuestoPasado: return [.sereno, .reposo]
        case .error, .iaNoPudo: return [.uy, .reposo]
        case .sincronizando, .pensando: return [.pensando, .reposo]
        case .escucha: return [.mira, .reposo]
        }
    }

    /// La cara del gesto: la que se ve en el centro del ciclo y la única con «Reducir movimiento».
    var caraPrincipal: MascotaCara { caras.first ?? .reposo }

    /// Si alterna la cara en el ciclo. «Pensando» no (se queda pensando todo el rato), como en la maqueta.
    var alternaCara: Bool { caras.count > 1 && self != .pensando }

    /// Si es un estado de la IA misma (chat, voz, borradores): no se apaga por sitio, solo con la preferencia maestra.
    var esDeLaIA: Bool {
        switch self {
        case .escucha, .pensando, .propone, .loHizo, .iaNoPudo: return true
        default: return false
        }
    }
}

/// Las ocho caras de la Gota (`EXPR` de `docs/ux/mascota-yalitto-2.3/fuente/yalittos.py`): ojos, boca y cejas.
/// «Dormido» no lo usa ningún estado de esta pieza; queda porque es parte del juego de caras de las maquetas.
enum MascotaCara: String, CaseIterable, Sendable {
    case reposo, feliz, curioso, pensando, mira, uy, sereno, dormido
}
