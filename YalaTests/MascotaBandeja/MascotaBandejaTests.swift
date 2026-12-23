//
//  MascotaBandejaTests.swift
//  YalaTests
//
//  Pieza 11 de la mascota Yala IA (card YAL-457): el encabezado compacto de la Bandeja (opción B) y el (i) del título.
//  La regla de las tres primeras aperturas, la de la barra de abajo y la de «Seleccionar», los textos en los 16 idiomas
//  y el cableado: el (i) no depende de «Mostrar ayudas», fuera el chip y la pista, «Guardar los N listos» abajo y la
//  Gota en el vacío y en el banner de los borradores de grupo.
//

import Foundation
import Testing

@testable import Yala

@Suite(.serialized)
@MainActor
struct MascotaBandejaTests {

    // MARK: - El texto de las tres primeras veces

    @Test
    func elTexto_saleLasTresPrimerasAperturas_yDespuesNo() {
        let almacen = makeIsolatedDefaults(prefix: "bandeja-texto")
        let salidas = (0..<6).map { _ in BandejaEncabezadoLogica.registrarApertura(defaults: almacen) }
        #expect(salidas == [true, true, true, false, false, false])
    }

    @Test
    func pasadoElTope_noSigueEscribiendo() {
        let almacen = makeIsolatedDefaults(prefix: "bandeja-tope")
        for _ in 0..<10 { _ = BandejaEncabezadoLogica.registrarApertura(defaults: almacen) }
        #expect(almacen.integer(forKey: BandejaEncabezadoLogica.clave) == BandejaEncabezadoLogica.aperturasConTexto)
    }

    @Test
    func laRegla_cuentaLasAperturasPrevias() {
        #expect(BandejaEncabezadoLogica.muestraTexto(aperturasPrevias: 0))
        #expect(BandejaEncabezadoLogica.muestraTexto(aperturasPrevias: 2))
        #expect(!BandejaEncabezadoLogica.muestraTexto(aperturasPrevias: 3))
    }

    // MARK: - La barra de abajo y «Seleccionar»

    @Test
    func laBarra_soloConDosListos_enPendientes_yFueraDeLaSeleccion() {
        typealias L = BandejaEncabezadoLogica
        #expect(L.muestraBarraGuardar(esListaDePendientes: true, enSeleccion: false, listos: 2))
        #expect(L.muestraBarraGuardar(esListaDePendientes: true, enSeleccion: false, listos: 7))
        #expect(!L.muestraBarraGuardar(esListaDePendientes: true, enSeleccion: false, listos: 1), "Con uno se desliza.")
        #expect(!L.muestraBarraGuardar(esListaDePendientes: true, enSeleccion: false, listos: 0), "Al día, sin barra.")
        #expect(!L.muestraBarraGuardar(esListaDePendientes: true, enSeleccion: true, listos: 3), "En selección manda su barra.")
        #expect(!L.muestraBarraGuardar(esListaDePendientes: false, enSeleccion: false, listos: 3), "Archivados y Avisos, sin barra.")
    }

    @Test
    func seleccionar_conBorradores_yFueraDeAvisos() {
        #expect(BandejaEncabezadoLogica.muestraSeleccionar(hayBorradores: true, enAvisos: false))
        #expect(!BandejaEncabezadoLogica.muestraSeleccionar(hayBorradores: false, enAvisos: false))
        #expect(!BandejaEncabezadoLogica.muestraSeleccionar(hayBorradores: true, enAvisos: true))
    }

    // MARK: - Textos

    private static let recursos = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Yala/Resources")

    @Test
    func losTextos_estanEnLosDieciseisIdiomas_conTodasLasClaves() throws {
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: Self.recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        let claves = ["info.etiqueta"] + MascotaPestanasTests.claves
        for idioma in idiomas {
            let tabla = Self.recursos.appendingPathComponent(idioma).appendingPathComponent("MascotaBandeja.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma) sin MascotaBandeja.strings")
            for clave in claves {
                #expect(!(datos["mascotaBandeja.\(clave)"] ?? "").isEmpty, "\(idioma) sin \(clave)")
            }
            #expect(datos.count == claves.count, "\(idioma): claves de más o de menos")
        }
    }

    @Test
    func enEspanol_elInfoDice_QueEsLaBandeja() throws {
        let tabla = Self.recursos.appendingPathComponent("es-419.lproj/MascotaBandeja.strings")
        let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String])
        #expect(datos["mascotaBandeja.info.etiqueta"] == "Qué es la Bandeja")
        #expect(!MascotaBandejaText.infoEtiqueta.hasPrefix("mascotaBandeja."), "La tabla no se carga en la app.")
    }

    // MARK: - Cableado

    private static func fuente(_ ruta: String) throws -> String {
        let url = recursos.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(ruta)
        return try String(contentsOf: url, encoding: .utf8)
    }

    /// La fuente sin las líneas de comentario: el porqué del (i) nombra a `InfoHintButton` y a «Mostrar ayudas».
    private static func codigo(_ ruta: String) throws -> String {
        try fuente(ruta).split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    @Test
    func elInfoDelTitulo_llevaLaGota_yNoDependeDeMostrarAyudas() throws {
        let titulo = try Self.codigo("Yala/App/Views/Inbox/BandejaEncabezado/BandejaTituloConInfo.swift")
        #expect(titulo.contains("InfoAyudaEtiqueta()"), "El (i) tiene que llevar la Gota (o el «?» de hoy con la mascota apagada).")
        #expect(titulo.contains("conMascota: appPreferences.muestraMascota(en: .ayuda)"))
        #expect(!titulo.contains("showWidgetHints"), "El (i) es el único sitio del texto: no puede esconderse con «Mostrar ayudas».")
        #expect(!titulo.contains("InfoHintButton"), "InfoHintButton se esconde con «Mostrar ayudas».")
        #expect(titulo.contains("message: L10n.Inbox.explainer"), "El globo enseña el texto de siempre.")
    }

    @Test
    func elEncabezado_yaNoLlevaElChipNiLaPista_yGuardaVaAbajo() throws {
        let bandeja = try Self.fuente("Yala/App/Views/Inbox/InboxView.swift")
        #expect(!bandeja.contains("L10n.Inbox.pendingBadge"), "El chip «N pendientes» salió del encabezado.")
        #expect(!bandeja.contains("L10n.Inbox.bulkHint"), "«Toca ✓ para elegir varios» salió del encabezado.")
        #expect(bandeja.contains("BandejaTituloConInfo()"), "El título con su (i) va en el encabezado.")
        #expect(!bandeja.contains("ToolbarItem(placement: .largeTitle) {"),
                "Lo que va en el sitio del título grande de la barra no llega a VoiceOver.")
        #expect(bandeja.contains("YalaToolbarTextButton(L10n.Common.select)"), "«Seleccionar» va con texto.")
        #expect(!bandeja.contains("YalaToolbarButton(systemName: \"checkmark.circle\""), "El ✓ ya no entra en la selección.")
        #expect(bandeja.contains(".modifier(BandejaBarraGuardarListos(muestra: showsSaveReadyBar) { saveReadyButton })"))
        #expect(bandeja.contains("BandejaEncabezadoLogica.registrarApertura()"))
        #expect(bandeja.contains("BandejaVaciaConMascota(title: L10n.Inbox.noPending"))

        let barra = try Self.fuente("Yala/App/Views/Inbox/BandejaEncabezado/BandejaBarraGuardarListos.swift")
        #expect(barra.contains(".safeAreaBar(edge: .bottom"), "Los botones fijos debajo de un scroll van en .safeAreaBar.")
    }

    @Test
    func elVacio_yElBanner_llevanLaGotaConSuInterruptor() throws {
        let vacio = try Self.fuente("Yala/App/Views/Inbox/BandejaEncabezado/BandejaVaciaConMascota.swift")
        #expect(vacio.contains("appPreferences.muestraMascota(en: .vaciosErroresCarga)"))
        // «Todo cae en la alcancía» (YAL-725): la escena de las fichas y el texto aprobado, con «correo». La Gota que habla
        // (YAL-623) queda para el texto de accesibilidad.
        #expect(vacio.contains("BandejaAlcancia("))
        #expect(vacio.contains("GotaQueHabla("))
        #expect(vacio.contains("MascotaEsperas1Texto.bandejaVacia"))
        let textos = try Self.fuente("Yala/Resources/es-419.lproj/MascotaEsperas1.strings")
        #expect(textos.contains("voz, fotos, correo, Apple Pay, Siri y pagos planificados."))
        #expect(vacio.contains("YalaEmptyState(icon: \"tray\""), "Con la mascota apagada, el vacío de siempre.")

        let scaffold = try Self.fuente("Yala/App/Views/Inbox/GroupDraftFinalizationScaffold.swift")
        #expect(scaffold.contains("if appPreferences.muestraMascota(en: .ayuda) {\n                MascotaInfoCirculo()"))
    }
}
