//
//  AsistenteCreacionNavegador.swift
//  Yala
//
//  Por dónde va un asistente de creación (`AsistenteCreacionView`), sin vista: qué pregunta se ve, a cuál vuelve
//  «Atrás», cuántas hay para la barra de progreso y a dónde lleva «Siguiente» cuando se entra desde el resumen para
//  cambiar una respuesta. Genérico en el paso: cada asistente pone su `enum` y la lista de pasos que tocan con lo
//  respondido (los pasos pueden aparecer o desaparecer: «Una sola vez» añade las fechas).
//

import Foundation

nonisolated struct AsistenteCreacionNavegador<Paso: Hashable>: Equatable {

    /// La pregunta que se ve.
    private(set) var actual: Paso
    /// Lo que se respondió con «Siguiente», en orden: «Atrás» vuelve por aquí.
    private(set) var historial: [Paso] = []
    /// Las preguntas que ya se pasaron con «Siguiente». Sirve para saber si hay algo respondido y para volver al
    /// resumen sin repetir las que ya se contestaron.
    private(set) var respondidos: Set<Paso> = []
    /// Hay que volver al resumen: se entró desde él a cambiar una respuesta, o se salió de él con «Atrás». «Siguiente»
    /// salta lo que ya está contestado y para solo en lo que falta (una pregunta que aparece nueva con el cambio, como
    /// «¿Cuáles?» o «¿A qué cuenta va?», o una que el cambio dejó sin respuesta: `olvidarRespuesta(_:)`).
    private(set) var vuelveA: Paso?
    /// Ya se creó: el asistente enseña a la Gota celebrando y se cierra solo. Vive aquí, con lo respondido, para que no se
    /// pierda si el contenido de la hoja se rehace (volvería a ofrecer «Crear»).
    private(set) var creado = false

    init(inicio: Paso) {
        actual = inicio
    }

    /// Se respondió al menos una pregunta: cerrar tiene que preguntar antes de tirar nada.
    var tieneRespuestas: Bool { !respondidos.isEmpty }

    var puedeRetroceder: Bool { !historial.isEmpty }

    /// La posición de la pregunta actual (desde 0) entre las que tocan ahora.
    func indice(en pasos: [Paso]) -> Int {
        pasos.firstIndex(of: actual) ?? 0
    }

    /// «Siguiente». Devuelve `false` si `actual` ya es la última (el que llama crea).
    @discardableResult
    mutating func avanzar(en pasos: [Paso]) -> Bool {
        guard let index = pasos.firstIndex(of: actual), index + 1 < pasos.count else { return false }
        respondidos.insert(actual)
        historial.append(actual)
        var siguiente = pasos[index + 1]
        if let destino = vuelveA {
            // De vuelta al resumen: la primera que falte por contestar, o el resumen si no falta ninguna. Lo de en
            // medio ya se contestó: «Atrás» desde el resumen vuelve a la que se acaba de cambiar.
            siguiente = pasos[(index + 1)...].first { $0 == destino || !respondidos.contains($0) } ?? destino
            if siguiente == destino { vuelveA = nil }
        }
        actual = siguiente
        return true
    }

    /// «Atrás». Salta lo que ya no toca (una pregunta que desapareció al cambiar otra respuesta). Desde el resumen (la
    /// última pregunta), o volviendo hacia él, recuerda la vuelta: «Siguiente» vuelve al resumen en cuanto lo demás
    /// esté contestado. Devuelve `false` si no hay dónde volver.
    @discardableResult
    mutating func retroceder(en pasos: [Paso]) -> Bool {
        let desde = actual
        while let anterior = historial.popLast() {
            if pasos.contains(anterior) {
                if desde == pasos.last { vuelveA = desde }
                if anterior == vuelveA { vuelveA = nil }
                actual = anterior
                return true
            }
        }
        return false
    }

    /// Tocar una respuesta del resumen: se va a esa pregunta y «Siguiente» vuelve al resumen.
    mutating func cambiar(_ paso: Paso, desde resumen: Paso) {
        guard paso != actual else { return }
        historial.append(actual)
        vuelveA = resumen
        actual = paso
    }

    /// Guardado con éxito.
    mutating func terminar() { creado = true }

    /// Un cambio dejó sin respuesta esta pregunta (otro tipo, otra categoría): de vuelta al resumen se vuelve a hacer.
    mutating func olvidarRespuesta(_ paso: Paso) {
        respondidos.remove(paso)
    }
}
