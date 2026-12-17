//
//  MascotaVaciosTests.swift
//  YalaTests
//
//  Pieza 6 de la mascota Yala IA (card YAL-452): vacíos, errores, carga lenta y Ajustes › Yala IA.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct MascotaVaciosTests {

    // MARK: - Qué cara pone en un vacío

    @Test(arguments: ["exclamationmark.triangle", "exclamationmark.triangle.fill", "exclamationmark.icloud"])
    func unIconoDeAviso_poneUy(icono: String) {
        #expect(MascotaVaciosReglas.estado(paraIcono: icono) == .error)
        #expect(MascotaVaciosReglas.estado(.segunIcono, icono: icono) == .error)
    }

    @Test(arguments: ["chart.line.uptrend.xyaxis", "magnifyingglass", "tag.fill", "list.bullet.rectangle", "target"])
    func unVacio_poneAyuda(icono: String) {
        #expect(MascotaVaciosReglas.estado(paraIcono: icono) == .ayuda)
    }

    @Test
    func laCaraPedida_mandaSobreElIcono_yNingunaNoPintaGota() {
        #expect(MascotaVaciosReglas.estado(.estado(.error), icono: "tag.fill") == .error)
        #expect(MascotaVaciosReglas.estado(.ninguna, icono: "exclamationmark.triangle") == nil)
    }

    @Test
    func elErrorDeRegistros_pideLaCaraDeUy() throws {
        let fuente = try fuente("Yala/App/Views/Records/Components/RecordsListLoadStates.swift")
        #expect(fuente.contains("mascota: .estado(.error)"))
    }

    @Test
    func losSaldosDeUnGrupoEnCero_noPintanDosMascotas() throws {
        let fuente = try fuente("Yala/App/Views/Groups/GroupBalancesView.swift")
        #expect(fuente.contains("mascota: isNew ? .segunIcono : .ninguna"))
    }

    @Test
    func elVacio_preguntaPorSuInterruptor() throws {
        let fuente = try fuente("Yala/App/Views/Shared/YalaEmptyState.swift")
        #expect(fuente.contains("appPreferences.muestraMascota(en: .vaciosErroresCarga)"))
    }

    // MARK: - Interruptores: la maestra y la de vacíos

    @Test
    func apagarVacios_devuelveLasTresPantallasAComoEstaban() {
        #expect(MascotaReglas.muestra(en: .vaciosErroresCarga, maestra: true, vaciosErroresCarga: false, presupuestosHitos: true, grupos: true) == false)
        #expect(MascotaReglas.muestra(en: .vaciosErroresCarga, maestra: true, vaciosErroresCarga: true, presupuestosHitos: true, grupos: true) == true)
    }

    @Test
    func apagarLaMaestra_apagaTodoMenosLaIA() {
        for sitio in MascotaSitio.allCases where sitio != .ia {
            #expect(MascotaReglas.muestra(en: sitio, maestra: false, vaciosErroresCarga: true, presupuestosHitos: true, grupos: true) == false)
        }
        // La IA misma (chat, voz, borradores, chispa) no depende de esta pantalla: sus estados son `esDeLaIA` y la
        // chispa no mira ninguna preferencia (pieza 1).
        #expect(MascotaEstado.allCases.filter(\.esDeLaIA).isEmpty == false)
    }

    @Test
    func losSitios_soloSeTocanConLaMaestraEncendida() {
        #expect(MascotaAjustesReglas.sitiosActivos(maestra: true))
        #expect(!MascotaAjustesReglas.sitiosActivos(maestra: false))
    }

    @Test
    func losInterruptores_guardanSuValor() {
        let defaults = makeIsolatedDefaults(prefix: "MascotaVaciosTests")
        let prefs = AppPreferences(defaults: defaults)
        prefs.mascotaEnVacios = false
        prefs.mascotaVisible = false
        let releidas = AppPreferences(defaults: defaults)
        #expect(releidas.mascotaEnVacios == false)
        #expect(releidas.mascotaVisible == false)
        #expect(releidas.muestraMascota(en: .vaciosErroresCarga) == false)
    }

    // MARK: - Tarjeta de Saldo y carga lenta

    @Test
    func laTarjetaDeSaldo_invitaSoloSinRegistros_yConLaMascota() {
        #expect(MascotaVaciosReglas.invitaAlPrimerGasto(esSaldo: true, sinRegistros: true, mascotaVisible: true))
        #expect(!MascotaVaciosReglas.invitaAlPrimerGasto(esSaldo: true, sinRegistros: false, mascotaVisible: true))
        #expect(!MascotaVaciosReglas.invitaAlPrimerGasto(esSaldo: false, sinRegistros: true, mascotaVisible: true))
        #expect(!MascotaVaciosReglas.invitaAlPrimerGasto(esSaldo: true, sinRegistros: true, mascotaVisible: false))
    }

    @Test
    func laCargaLenta_esperaDiezSegundos() {
        #expect(MascotaVaciosReglas.esperaCargaLenta == .seconds(10))
    }

    @Test
    func elEsqueleto_diceLaFraseSoloConSuInterruptor() throws {
        let fuente = try fuente("Yala/App/Views/Shared/SkeletonView.swift")
        #expect(fuente.contains("cargaLenta && appPreferences.muestraMascota(en: .vaciosErroresCarga)"))
        #expect(fuente.contains("MascotaVaciosReglas.esperaCargaLenta"))
    }

    // MARK: - Textos

    @Test
    func losTextos_estanEnLosDieciseisIdiomas() throws {
        let recursos = raiz().appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let tabla = recursos.appendingPathComponent(idioma).appendingPathComponent("MascotaVacios.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma) sin MascotaVacios.strings")
            for clave in MascotaVaciosText.claves {
                let valor = datos["mascotavacios.\(clave)"] ?? ""
                #expect(!valor.isEmpty, "\(idioma) sin \(clave)")
            }
            #expect((datos["mascotavacios.ajustes.saludo"] ?? "").contains("Yala IA"), "\(idioma): el nombre no se traduce")
            #expect((datos["mascotavacios.carga.lenta"] ?? "").contains("iCloud"), "\(idioma): iCloud no se traduce")
        }
    }

    @Test
    func elEspanolNeutro_diceLoDecidido() throws {
        let tabla = raiz().appendingPathComponent("Yala/Resources/es-419.lproj/MascotaVacios.strings")
        let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String])
        #expect(datos["mascotavacios.vacio.saldo"] == "Aquí verás cómo va tu saldo cuando registres tu primer gasto.")
        #expect(datos["mascotavacios.carga.lenta"] == "Traigo tus datos de iCloud; puede tardar un poco.")
        #expect(datos["mascotavacios.ajustes.saludo"] == "Soy Yala IA. Elige dónde aparezco.")
        #expect(datos["mascotavacios.ajustes.pie"] == "En el chat, la voz y todo lo que hace la IA siempre está: es Yala IA.")
    }

    // MARK: - Utilidades

    private func raiz() -> URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private func fuente(_ ruta: String) throws -> String {
        try String(contentsOf: raiz().appendingPathComponent(ruta), encoding: .utf8)
    }
}
