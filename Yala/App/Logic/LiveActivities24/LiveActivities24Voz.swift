//
//  LiveActivities24Voz.swift
//  Yala
//
//  La tarjeta del registro por voz. Mientras dicta: «Escuchando…», el reloj y las últimas palabras, con «Cancelar» y
//  «Listo». Al salir de Yala la grabación se pausa (no hay audio en segundo plano) y la tarjeta dice «En pausa» con
//  «Seguir», que abre Yala y sigue grabando. Al terminar: «En tu Bandeja» con lo entendido. Sin Pro, sin tarjeta.
//
//  La hoja de voz manda: la tarjeta solo pinta lo que la hoja le cuenta, y sus botones dejan una petición
//  (`peticion`) que la hoja atiende con sus propios caminos de «Listo», «Cancelar» y seguir.
//

import ActivityKit
import Foundation
import Observation

@MainActor
@Observable
final class LiveActivities24Voz {
    static let shared = LiveActivities24Voz()

    enum Peticion: Equatable {
        case listo
        case cancelar
        case seguir
    }

    /// Lo último que pidió un botón de la tarjeta. La hoja lo consume con `consumir()`.
    private(set) var peticion: Peticion?

    private var actividad: Activity<TarjetaVozAtributos>?
    /// La tarjeta del dictado de este proceso; `nil` si no hay ninguno.
    var idTarjeta: String? { actividad?.id }
    private var ultimoTexto = ""
    private var ultimaActualizacion: Date = .distantPast
    /// iOS limita la frecuencia con que una tarjeta cambia: las palabras se mandan como mucho cada 2 segundos.
    static let intervaloDeTexto: TimeInterval = 2

    func pedirListo() { peticion = .listo }
    func pedirCancelar() { peticion = .cancelar }
    func pedirSeguir() { peticion = .seguir }

    func consumir() -> Peticion? {
        defer { peticion = nil }
        return peticion
    }

    // MARK: Estados

    static func estado(_ fase: LiveActivities24Logica.FaseVoz, duracion: TimeInterval, texto: String,
                       ahora: Date = .now) -> TarjetaVivaEstado {
        typealias T = LiveActivities24Texto
        var titulo = T.Voz.escuchando
        var detalle = texto.isEmpty ? T.Voz.escuchandoDetalle : ultimasPalabras(texto)
        var icono = "waveform"
        var tono = TarjetaVivaTono.accion
        var relojDesde: Date? = ahora.addingTimeInterval(-duracion)
        var relojPausado: String?
        switch fase {
        case .escuchando: break
        case .pausa:
            titulo = T.Voz.pausa
            detalle = T.Voz.pausaDetalle
            icono = "pause.circle.fill"
            tono = .saber
            relojDesde = nil
            relojPausado = reloj(duracion)
        case .bandeja:
            titulo = T.Voz.bandeja
            detalle = texto
            icono = "tray.fill"
            tono = .hecho
            relojDesde = nil
        case .error:
            titulo = T.Voz.error
            detalle = T.Voz.errorDetalle
            icono = "exclamationmark.bubble.fill"
            tono = .saber
            relojDesde = nil
        }
        let botones: [TarjetaVivaBoton]
        switch LiveActivities24Logica.botonesVoz(fase) {
        case .cancelarYListo:
            botones = [
                TarjetaVivaBoton(titulo: T.Boton.cancelar, accion: .vozCancelar, principal: false, enlace: nil,
                                 etiquetaAccesible: T.Accesible.cancelar),
                TarjetaVivaBoton(titulo: T.Boton.listo, accion: .vozListo, principal: true, enlace: nil,
                                 etiquetaAccesible: T.Accesible.listo),
            ]
        case .seguir:
            botones = [TarjetaVivaBoton(titulo: T.Boton.seguir, accion: .vozSeguir, principal: true, enlace: nil,
                                        etiquetaAccesible: T.Accesible.seguir)]
        case .ninguno:
            botones = []
        }
        let terminado = LiveActivities24Logica.vozTermina(fase)
        return TarjetaVivaEstado(
            cabecera: T.Cabecera.voz, icono: icono, tono: tono, titulo: titulo, cifra: "", detalle: detalle,
            pildoras: [], botones: botones, compacto: terminado ? "✓" : "", terminado: terminado, progreso: nil,
            tramo: nil, relojDesde: relojDesde, relojPausado: relojPausado,
            enlace: LiveActivities24Enlaces.url(destino: "inbox")?.absoluteString,
            resumenAccesible: [titulo, detalle].filter { !$0.isEmpty }.joined(separator: ", "))
    }

    /// «1:07»: el reloj parado de la pausa, como lo cuenta la hoja.
    nonisolated static func reloj(_ duracion: TimeInterval) -> String {
        let total = max(0, Int(duracion.rounded(.down)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Las últimas palabras que caben en dos líneas de la tarjeta.
    nonisolated static func ultimasPalabras(_ texto: String, maximo: Int = 60) -> String {
        let limpio = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard limpio.count > maximo else { return limpio }
        let cola = limpio.suffix(maximo)
        let desdePalabra = cola.drop { !$0.isWhitespace }.trimmingCharacters(in: .whitespaces)
        return "…" + (desdePalabra.isEmpty ? String(cola) : desdePalabra)
    }

    // MARK: Lo que cuenta la hoja

    /// Empezó a escuchar. Sin Pro (la prueba de cortesía), sin tarjeta.
    func empezar(duracion: TimeInterval = 0) {
        guard FeatureGateService.shared.isProUser else { return }
        ultimoTexto = ""
        if let actividad {
            Task { await LiveActivities24Gestor.actualizar(actividad, estado: Self.estado(.escuchando, duracion: duracion, texto: "")) }
            return
        }
        actividad = LiveActivities24Gestor.abrir(
            TarjetaVozAtributos(sesion: UUID().uuidString), estado: Self.estado(.escuchando, duracion: duracion, texto: ""))
    }

    func escuchando(duracion: TimeInterval, texto: String, ahora: Date = .now) {
        guard let actividad, texto != ultimoTexto,
              ahora.timeIntervalSince(ultimaActualizacion) >= Self.intervaloDeTexto else { return }
        ultimoTexto = texto
        ultimaActualizacion = ahora
        Task { await LiveActivities24Gestor.actualizar(actividad, estado: Self.estado(.escuchando, duracion: duracion, texto: texto)) }
    }

    func pausada(duracion: TimeInterval) {
        guard let actividad else { return }
        Task { await LiveActivities24Gestor.actualizar(actividad, estado: Self.estado(.pausa, duracion: duracion, texto: "")) }
    }

    func reanudada(duracion: TimeInterval) {
        guard let actividad else { return }
        Task { await LiveActivities24Gestor.actualizar(actividad, estado: Self.estado(.escuchando, duracion: duracion, texto: ultimoTexto)) }
    }

    /// Terminó: lo entendido quedó en la Bandeja (o no se entendió). La tarjeta lo enseña 2 minutos.
    func terminar(resumen: String?) {
        guard let actividad else { return }
        self.actividad = nil
        let fase: LiveActivities24Logica.FaseVoz = resumen == nil ? .error : .bandeja
        Task {
            await LiveActivities24Gestor.actualizar(
                actividad, estado: Self.estado(fase, duracion: 0, texto: resumen ?? ""), terminado: true)
        }
    }

    /// Cancelar o cerrar la hoja sin nada: la tarjeta se va en el acto.
    func cerrar() {
        guard let actividad else { return }
        self.actividad = nil
        Task { await LiveActivities24Gestor.cerrar(actividad) }
    }
}
