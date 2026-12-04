//
//  AccesoCompartidoLogicTests.swift
//  YalaTests
//
//  Compartido estándar (29-nov-2026): la lógica pura del botón «Compartido» y de la hoja «Grupo | Persona». Fechas fijas,
//  defaults aislados.
//

import Foundation
import Testing
@testable import Yala

@Suite("Compartido estándar · lógica del acceso")
struct AccesoCompartidoLogicTests {

    private typealias Logic = AccesoCompartidoLogic
    private let base = Date(timeIntervalSince1970: 1_790_000_000)

    private func destino(_ nombre: String, persona: Bool = false, creadoHaceDias: Double = 30) -> Logic.Destino {
        Logic.Destino(id: UUID(), nombre: nombre, esPersona: persona,
                      creadoEn: base.addingTimeInterval(-creadoHaceDias * 86_400))
    }

    // MARK: - Orden por actividad reciente

    @Test func elGastoMasRecienteVaPrimero() {
        let viaje = destino("Viaje")
        let casa = destino("Casa")
        let oficina = destino("Oficina")
        let actividad = [
            viaje.id: base.addingTimeInterval(-3 * 86_400),
            casa.id: base.addingTimeInterval(-1 * 86_400),
            oficina.id: base.addingTimeInterval(-10 * 86_400),
        ]
        let orden = Logic.ordenar([viaje, casa, oficina], ultimaActividad: actividad).map(\.nombre)
        #expect(orden == ["Casa", "Viaje", "Oficina"])
    }

    @Test func sinGastosCuentaLaFechaDeCreacion() {
        let nuevo = destino("Nuevo", creadoHaceDias: 0.5)
        let viejo = destino("Viejo", creadoHaceDias: 100)
        let conGasto = destino("Con gasto", creadoHaceDias: 200)
        let actividad = [conGasto.id: base.addingTimeInterval(-2 * 86_400)]
        let orden = Logic.ordenar([viejo, conGasto, nuevo], ultimaActividad: actividad).map(\.nombre)
        #expect(orden == ["Nuevo", "Con gasto", "Viejo"])
    }

    @Test func unGastoAnteriorALaCreacionNoLeResta() {
        let importado = destino("Importado", creadoHaceDias: 1)
        let otro = destino("Otro", creadoHaceDias: 5)
        let actividad = [importado.id: base.addingTimeInterval(-400 * 86_400)]
        #expect(Logic.actividad(importado, ultimaActividad: actividad) == importado.creadoEn)
        #expect(Logic.ordenar([otro, importado], ultimaActividad: actividad).first?.nombre == "Importado")
    }

    @Test func empatePorNombreSinTildesNiMayusculas() {
        let a = Logic.Destino(id: UUID(), nombre: "Óscar", esPersona: true, creadoEn: base)
        let b = Logic.Destino(id: UUID(), nombre: "ana", esPersona: true, creadoEn: base)
        let c = Logic.Destino(id: UUID(), nombre: "Beto", esPersona: true, creadoEn: base)
        #expect(Logic.ordenar([a, c, b], ultimaActividad: [:]).map(\.nombre) == ["ana", "Beto", "Óscar"])
    }

    // MARK: - Segmentos

    @Test func cadaLadoEnseñaSoloLoSuyo() {
        let grupo = destino("Viaje")
        let persona = destino("Marta", persona: true)
        #expect(Logic.destinos([grupo, persona], en: .grupo, ultimaActividad: [:]).map(\.nombre) == ["Viaje"])
        #expect(Logic.destinos([grupo, persona], en: .persona, ultimaActividad: [:]).map(\.nombre) == ["Marta"])
    }

    @Test func segmentoInicial_loElegidoManda() {
        #expect(Logic.segmentoInicial(elegidoEsPersona: true, ultimoUsado: .grupo) == .persona)
        #expect(Logic.segmentoInicial(elegidoEsPersona: false, ultimoUsado: .persona) == .grupo)
    }

    @Test func segmentoInicial_sinElegido_elUltimoUsado_yAlPrincipioGrupo() {
        #expect(Logic.segmentoInicial(elegidoEsPersona: nil, ultimoUsado: .persona) == .persona)
        #expect(Logic.segmentoInicial(elegidoEsPersona: nil, ultimoUsado: nil) == .grupo)
    }

    @Test func segmentoInicial_unLadoVacioCedeAlOtro() {
        // Sin grupos ni «Crear grupo», pero con «Escribir un nombre»: abre en Persona.
        #expect(Logic.segmentoInicial(elegidoEsPersona: nil, ultimoUsado: nil,
                                      grupoTieneAlgo: false, personaTieneAlgo: true) == .persona)
        // Al revés también.
        #expect(Logic.segmentoInicial(elegidoEsPersona: nil, ultimoUsado: .persona,
                                      grupoTieneAlgo: true, personaTieneAlgo: false) == .grupo)
        // Los dos vacíos: el preferido de siempre.
        #expect(Logic.segmentoInicial(elegidoEsPersona: nil, ultimoUsado: .persona,
                                      grupoTieneAlgo: false, personaTieneAlgo: false) == .persona)
        // Lo elegido manda aunque su lado no tenga acción.
        #expect(Logic.segmentoInicial(elegidoEsPersona: false, ultimoUsado: nil,
                                      grupoTieneAlgo: false, personaTieneAlgo: true) == .grupo)
    }

    @Test func elUltimoSegmentoSeRecuerda() throws {
        let defaults = try #require(testDefaults(suiteName: "AccesoCompartidoLogicTests.\(UUID().uuidString)"))
        #expect(AccesoCompartidoUltimoSegmento.leer(defaults) == nil)
        AccesoCompartidoUltimoSegmento.guardar(.persona, defaults)
        #expect(AccesoCompartidoUltimoSegmento.leer(defaults) == .persona)
        defaults.set("otra-cosa", forKey: AccesoCompartidoUltimoSegmento.clave)
        #expect(AccesoCompartidoUltimoSegmento.leer(defaults) == nil)
    }

    // MARK: - Bolitas por fila

    @Test func textoNormal_entreTresYCuatro() {
        #expect(Logic.columnas(ancho: 361, anchoBolita: 76, separacion: 12, esAccesibilidad: false) == 4)
        #expect(Logic.columnas(ancho: 300, anchoBolita: 76, separacion: 12, esAccesibilidad: false) == 3)
        #expect(Logic.columnas(ancho: 900, anchoBolita: 76, separacion: 12, esAccesibilidad: false) == 4)
        #expect(Logic.columnas(ancho: 200, anchoBolita: 76, separacion: 12, esAccesibilidad: false) == 3)
    }

    @Test func accesibilidad_dosOUnaSiNoCabenDos() {
        #expect(Logic.columnas(ancho: 361, anchoBolita: 130, separacion: 12, esAccesibilidad: true) == 2)
        #expect(Logic.columnas(ancho: 200, anchoBolita: 150, separacion: 12, esAccesibilidad: true) == 1)
        #expect(Logic.columnas(ancho: 0, anchoBolita: 150, separacion: 12, esAccesibilidad: true) == 2)
    }

    // MARK: - El botón

    @Test func nuevoRegistro_soloUnGastoConDondeApuntarlo() {
        #expect(Logic.estadoNuevoRegistro(esGasto: true, esTransferencia: false, hayDestinos: true, usaMiParte: false)
            == .activo)
        #expect(Logic.estadoNuevoRegistro(esGasto: false, esTransferencia: false, hayDestinos: true, usaMiParte: false)
            == .oculto)
        #expect(Logic.estadoNuevoRegistro(esGasto: true, esTransferencia: true, hayDestinos: true, usaMiParte: false)
            == .oculto)
        #expect(Logic.estadoNuevoRegistro(esGasto: true, esTransferencia: false, hayDestinos: false, usaMiParte: false)
            == .oculto)
    }

    @Test func nuevoRegistro_conMiParte_apagadoYDicePorQue() {
        #expect(Logic.estadoNuevoRegistro(esGasto: true, esTransferencia: false, hayDestinos: true, usaMiParte: true)
            == .apagado(.miParte))
    }

    @Test func editar_conservaLasReglasDeConvertir() {
        #expect(Logic.estadoEditar(veredicto: .eligible, esGasto: true, hayDestinos: true, haySinGuardar: false)
            == .activo)
        #expect(Logic.estadoEditar(veredicto: .notOffered, esGasto: true, hayDestinos: true, haySinGuardar: false)
            == .oculto)
        #expect(Logic.estadoEditar(veredicto: .eligible, esGasto: true, hayDestinos: false, haySinGuardar: false)
            == .oculto)
        #expect(Logic.estadoEditar(veredicto: .eligible, esGasto: false, hayDestinos: true, haySinGuardar: false)
            == .oculto)
        #expect(Logic.estadoEditar(veredicto: .blockedByPersonalSplit, esGasto: true, hayDestinos: true,
                                   haySinGuardar: false) == .apagado(.miParte))
    }

    /// Lo sin guardar va primero: quien acaba de quitar «Mi parte» tiene que guardar, no quitarla otra vez.
    @Test func editar_loSinGuardarVaPrimero() {
        #expect(Logic.estadoEditar(veredicto: .blockedByPersonalSplit, esGasto: true, hayDestinos: true,
                                   haySinGuardar: true) == .apagado(.sinGuardar))
        #expect(Logic.estadoEditar(veredicto: .eligible, esGasto: true, hayDestinos: true, haySinGuardar: true)
            == .apagado(.sinGuardar))
    }

    // MARK: - Textos

    @Test func losTextosExistenEnLosDieciseisIdiomas() throws {
        let idiomas = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl", "pt-BR",
                       "pt-PT", "pt", "zh-Hans"]
        let claves = ["boton", "yo", "botonHint", "hojaTitulo", "segmentos", "grupo", "persona", "crearGrupo",
                      "crearGrupoHint", "vacioGrupo", "vacioPersona", "quitar", "elegido", "miParteNuevo"]
        for idioma in idiomas {
            let ruta = try #require(
                Bundle.main.path(forResource: "AccesoCompartido", ofType: "strings", inDirectory: nil,
                                 forLocalization: idioma),
                "Falta AccesoCompartido.strings en \(idioma)")
            let tabla = try #require(NSDictionary(contentsOfFile: ruta) as? [String: String])
            for clave in claves {
                let valor = tabla["accesoCompartido.\(clave)"] ?? ""
                #expect(!valor.isEmpty, "Falta accesoCompartido.\(clave) en \(idioma)")
            }
        }
    }

    @Test func esAR_vaEnVoseo_yElRestoDelEspanolEnNeutro() throws {
        func tabla(_ idioma: String) throws -> [String: String] {
            let ruta = try #require(Bundle.main.path(
                forResource: "AccesoCompartido", ofType: "strings", inDirectory: nil, forLocalization: idioma))
            return try #require(NSDictionary(contentsOfFile: ruta) as? [String: String])
        }
        let ar = try tabla("es-AR")
        #expect(ar["accesoCompartido.botonHint"]?.hasPrefix("Elegí") == true)
        for idioma in ["es", "es-419", "es-ES"] {
            let t = try tabla(idioma)
            #expect(t["accesoCompartido.botonHint"]?.hasPrefix("Elige") == true, "\(idioma) no va en neutro")
            #expect(!(t.values.contains { $0.contains("vosotros") || $0.contains("tenéis") }))
        }
    }
}
