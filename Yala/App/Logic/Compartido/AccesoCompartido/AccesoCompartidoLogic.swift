//
//  AccesoCompartidoLogic.swift
//  Yala
//
//  Compartido estándar (encargo del 29-nov-2026): un solo botón «Compartido» en la fila de chips de todos los registros
//  (Bandeja, Esto leí, Nuevo registro, Editar gasto y el gasto dentro de Compartido) y una sola hoja para elegir con quién,
//  con «Grupo | Persona» arriba y los grupos o personas como bolitas. Aquí, lo que decide esa hoja y ese botón, sin
//  SwiftData: qué segmento abre, en qué orden salen las bolitas, cuántas caben por fila y cuándo se enseña el botón. La
//  lógica de convertir y compartir no cambia: solo el acceso (Paso 0 del encargo, D1-D10).
//

import Foundation

nonisolated enum AccesoCompartidoLogic {

    /// Los dos lados de la hoja.
    enum Segmento: String, CaseIterable, Sendable {
        case grupo
        case persona
    }

    /// Lo que hace falta de un grupo o persona para ordenarlo, sin `@Model`.
    struct Destino: Equatable, Sendable {
        let id: UUID
        let nombre: String
        let esPersona: Bool
        /// Cuándo se creó el grupo: la actividad de un grupo sin gastos.
        let creadoEn: Date
    }

    // MARK: - Segmentos

    /// El segmento al que pertenece un destino.
    static func segmento(esPersona: Bool) -> Segmento {
        esPersona ? .persona : .grupo
    }

    /// Los destinos de un segmento, en el orden de la hoja.
    static func destinos(_ todos: [Destino], en segmento: Segmento, ultimaActividad: [UUID: Date]) -> [Destino] {
        ordenar(todos.filter { self.segmento(esPersona: $0.esPersona) == segmento }, ultimaActividad: ultimaActividad)
    }

    /// Con qué segmento abre la hoja (D4): el de lo ya elegido; si no hay nada elegido, el último usado; si nunca se usó,
    /// Grupo. Un lado sin nada que enseñar (ni bolitas ni acción arriba) cede al otro si el otro tiene algo: «¿Con quién?»
    /// sin nadie todavía abre en «Escribir un nombre», no en un Grupo vacío.
    static func segmentoInicial(
        elegidoEsPersona: Bool?, ultimoUsado: Segmento?, grupoTieneAlgo: Bool = true, personaTieneAlgo: Bool = true
    ) -> Segmento {
        if let elegidoEsPersona { return segmento(esPersona: elegidoEsPersona) }
        let preferido = ultimoUsado ?? .grupo
        let tieneAlgo: (Segmento) -> Bool = { $0 == .grupo ? grupoTieneAlgo : personaTieneAlgo }
        if !tieneAlgo(preferido) {
            let otro: Segmento = preferido == .grupo ? .persona : .grupo
            if tieneAlgo(otro) { return otro }
        }
        return preferido
    }

    // MARK: - Orden por actividad reciente

    /// El grupo o la persona con el gasto más reciente primero (D3). Sin gastos cuenta la fecha en que se creó. Empate,
    /// por nombre (sin distinguir mayúsculas ni tildes) y, al final, por id para que el orden no salte entre aperturas.
    static func ordenar(_ destinos: [Destino], ultimaActividad: [UUID: Date]) -> [Destino] {
        destinos.sorted { lhs, rhs in
            let a = actividad(lhs, ultimaActividad: ultimaActividad)
            let b = actividad(rhs, ultimaActividad: ultimaActividad)
            if a != b { return a > b }
            let nombres = lhs.nombre.compare(
                rhs.nombre, options: [.caseInsensitive, .diacriticInsensitive], range: nil, locale: nil)
            if nombres != .orderedSame { return nombres == .orderedAscending }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    /// La última actividad de un destino: su gasto más reciente o, sin gastos, cuándo se creó. Un gasto anterior a la
    /// creación (importado) no le resta: manda la más reciente de las dos.
    static func actividad(_ destino: Destino, ultimaActividad: [UUID: Date]) -> Date {
        guard let gasto = ultimaActividad[destino.id] else { return destino.creadoEn }
        return max(gasto, destino.creadoEn)
    }

    // MARK: - Bolitas por fila

    /// Cuántas bolitas caben por fila (D10): entre 3 y 4 con texto normal según el ancho; con tamaños de accesibilidad,
    /// 2 (y 1 si ni dos caben). `anchoBolita` es el ancho mínimo de una bolita ya escalado con el texto.
    static func columnas(ancho: Double, anchoBolita: Double, separacion: Double, esAccesibilidad: Bool) -> Int {
        guard ancho > 0, anchoBolita > 0 else { return esAccesibilidad ? 2 : 3 }
        let caben = Int(((ancho + separacion) / (anchoBolita + separacion)).rounded(.down))
        if esAccesibilidad { return max(1, min(2, caben)) }
        return max(3, min(4, caben))
    }

    // MARK: - El botón

    /// Cómo se ve el botón «Compartido».
    enum EstadoBoton: Equatable, Sendable {
        /// No se enseña.
        case oculto
        /// Se toca y abre la hoja.
        case activo
        /// Se ve apagado y dice por qué (D6).
        case apagado(Motivo)
    }

    enum Motivo: Equatable, Sendable {
        /// Guardó o puso solo su parte con «Mi parte».
        case miParte
        /// Hay cambios sin guardar en un registro ya guardado.
        case sinGuardar
    }

    /// Nuevo registro (D6): un gasto, no una transferencia, con algún grupo o persona donde apuntarlo. Con «Mi parte»,
    /// apagado: el gasto compartido reparte el total, y «Mi parte» ya dice cuánto es tuyo.
    static func estadoNuevoRegistro(esGasto: Bool, esTransferencia: Bool, hayDestinos: Bool, usaMiParte: Bool)
        -> EstadoBoton {
        guard esGasto, !esTransferencia, hayDestinos else { return .oculto }
        return usaMiParte ? .apagado(.miParte) : .activo
    }

    /// Editar un registro guardado: el veredicto de `PersonalToGroupConversionLogic` de siempre, con lo sin guardar
    /// primero (el veredicto se leyó del registro guardado: quien acaba de quitar «Mi parte» tiene que guardar).
    static func estadoEditar(
        veredicto: PersonalToGroupConversionLogic.Verdict, esGasto: Bool, hayDestinos: Bool, haySinGuardar: Bool
    ) -> EstadoBoton {
        guard veredicto != .notOffered, esGasto, hayDestinos else { return .oculto }
        if haySinGuardar { return .apagado(.sinGuardar) }
        return veredicto == .blockedByPersonalSplit ? .apagado(.miParte) : .activo
    }
}

/// El último segmento usado en la hoja, como marca de este teléfono (D4). Solo recuerda una costumbre: no viaja a la nube
/// y perderla no cambia ningún dato.
nonisolated enum AccesoCompartidoUltimoSegmento {
    static let clave = "accesoCompartido.ultimoSegmento"

    static func leer(_ defaults: UserDefaults = .standard) -> AccesoCompartidoLogic.Segmento? {
        defaults.string(forKey: clave).flatMap(AccesoCompartidoLogic.Segmento.init(rawValue:))
    }

    static func guardar(_ segmento: AccesoCompartidoLogic.Segmento, _ defaults: UserDefaults = .standard) {
        defaults.set(segmento.rawValue, forKey: clave)
    }
}
