//
//  MascotaBurbujaYAlturaTests.swift
//  YalaTests
//
//  La mascota cuenta en el Panel, dos veces como mucho, que se la puede esconder; y escondida se deja a cualquier altura
//  del borde (card YAL-815).
//

import Foundation
import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite("Mascota: burbuja y altura")
struct MascotaBurbujaYAlturaTests {

    // MARK: - Los avisos

    private let hoy = Date(timeIntervalSince1970: 1_800_000_000)
    private func dias(_ n: Double) -> Date { hoy.addingTimeInterval(n * 24 * 60 * 60) }

    private var trasElPrimero: MascotaBurbujaMemoria {
        MascotaBurbujaLogic.alMostrar(.primero, MascotaBurbujaMemoria(), ahora: hoy)
    }

    @Test func primeraVez_saleElPrimero_yQuedaApuntado() {
        #expect(MascotaBurbujaLogic.aviso(MascotaBurbujaMemoria(), ahora: hoy) == .primero)
        #expect(trasElPrimero.mostradas == 1)
        #expect(trasElPrimero.primeraVez == hoy.timeIntervalSince1970)
    }

    @Test func antesDeSieteDias_nada_yALosSiete_elSegundo() {
        #expect(MascotaBurbujaLogic.aviso(trasElPrimero, ahora: hoy) == nil)
        #expect(MascotaBurbujaLogic.aviso(trasElPrimero, ahora: dias(7).addingTimeInterval(-1)) == nil)
        #expect(MascotaBurbujaLogic.aviso(trasElPrimero, ahora: dias(7)) == .segundo)
        #expect(MascotaBurbujaLogic.aviso(trasElPrimero, ahora: dias(90)) == .segundo)
        #expect(MascotaBurbujaLogic.aviso(trasElPrimero, ahora: dias(-30)) == nil, "El reloj del teléfono atrasado.")
    }

    @Test func nuncaHayUnTercero() {
        let tras = MascotaBurbujaLogic.alMostrar(.segundo, trasElPrimero, ahora: dias(7))
        #expect(tras.mostradas == 2)
        #expect(tras.primeraVez == hoy.timeIntervalSince1970)
        for n in [7.0, 14, 21, 365] { #expect(MascotaBurbujaLogic.aviso(tras, ahora: dias(n)) == nil) }
    }

    @Test func siLaEscondioAlgunaVez_oYaLoEstaba_ningunAviso() {
        for base in [MascotaBurbujaMemoria(), trasElPrimero] {
            var alguna = base
            alguna.escondidaAlgunaVez = true
            #expect(MascotaBurbujaLogic.aviso(alguna, ahora: dias(8)) == nil)
            var ahora = base
            ahora.escondida = true
            #expect(MascotaBurbujaLogic.aviso(ahora, ahora: dias(8)) == nil)
        }
    }

    @Test func soloConElPanelYLaMascotaDeVerdadALaVista() {
        func seVe(_ panel: Bool = true, _ pagina: Bool = true, _ fase: ScenePhase = .active, tapada: Bool = false,
                  pasos: Bool = false) -> Bool {
            MascotaBurbujaLogic.seVe(enElPanel: panel, paginaVisible: pagina, fase: fase, tapada: tapada,
                                     primerosPasos: pasos)
        }
        #expect(seVe())
        #expect(!seVe(false), "Otra página.")
        #expect(!seVe(true, false), "El Panel montado detrás de otra.")
        #expect(!seVe(true, true, .inactive) && !seVe(true, true, .background))
        #expect(!seVe(tapada: true), "El abanico del «+» abierto.")
        #expect(!seVe(pasos: true), "Primeros pasos a medias: nada enseña consejos.")
    }

    /// Con la mascota apagada `BotonMas` no monta la vista, y solo el Panel enciende los avisos.
    @Test func cableado_soloElPanel_yTodoOcultamientoCuenta() throws {
        let panel = try Self.codigo("Yala/App/Views/Panel/PanelView.swift")
        #expect(panel.contains(".environment(\\.mascotaAvisaAqui, "))
        for otra in ["Yala/App/Views/Statistics/DetailContainerView.swift",
                     "Yala/App/Views/Records/RecordsStandaloneView.swift",
                     "Yala/App/Views/Groups/GroupsContainerView.swift",
                     "Yala/App/Views/Shared/FABStackView.swift"] {
            #expect(!(try Self.codigo(otra).contains("mascotaAvisaAqui")), "\(otra)")
        }
        let vista = try Self.codigo("Yala/App/Views/Shared/MascotaEscondible/MascotaEscondible.swift")
        #expect(vista.components(separatedBy: "escondida = valor").count == 2, "Un solo sitio la esconde.")
        #expect(vista.contains("escondidaAlgunaVez = true"))
    }

    // MARK: - La altura

    /// Un iPhone 17 Pro en vertical: la hora mide 62 y la página acaba en 791.
    private let vertical = MascotaPagina(pagina: CGRect(x: 0, y: 62, width: 402, height: 729), seguraAbajo: 83,
                                        seguraDeLaVentana: 62)
    private let base: CGFloat = 690

    @Test func elSitio_empiezaBajoLaBarra_yMideLaVentanaEntera() {
        #expect(vertical.altoVentana == 874)
        let media = MascotaEscondibleLogic.toque.height / 2
        #expect(vertical.arriba == 62 + MascotaPagina.barra + media, "El Panel pinta bajo su barra.")
        let conTitulo = MascotaPagina(pagina: CGRect(x: 0, y: 168, width: 402, height: 623), seguraAbajo: 83,
                                     seguraDeLaVentana: 62)
        #expect(conTitulo.arriba == 168 + media)
    }

    @Test func sinAlturaGuardada_quedaDondeSiempre() {
        #expect(MascotaAlturaLogic.centro(altura: nil, base: base, sitio: vertical) == base)
        #expect(MascotaAlturaLogic.centro(altura: 0.3, base: base, sitio: MascotaPagina()) == base, "Aún sin medir.")
    }

    @Test func sigueAlDedo_sinSalirseDelAreaSegura() {
        func centro(_ arrastre: CGFloat) -> CGFloat {
            MascotaAlturaLogic.centro(altura: nil, arrastre: arrastre, base: base, sitio: vertical)
        }
        #expect(centro(-200) == base - 200)
        #expect(centro(-5_000) == vertical.arriba)
        #expect(centro(80) == base, "Más abajo está el «+».")
    }

    @Test func loQueSeSuelta_esLoQueSeRecuerda() throws {
        let altura = try #require(MascotaAlturaLogic.altura(centro: 400, base: base, sitio: vertical))
        #expect(abs(MascotaAlturaLogic.centro(altura: altura, base: base, sitio: vertical) - 400) < 0.01)
        #expect(MascotaAlturaLogic.altura(centro: base, base: base, sitio: vertical) == nil)
    }

    /// Girado, en iPad o en el Duo se recorta al pintar, y al volver está donde estaba.
    @Test func alGirar_sigueDentro_yNoSePierde() throws {
        let girado = MascotaPagina(pagina: CGRect(x: 62, y: 0, width: 750, height: 331), seguraAbajo: 71,
                                  seguraDeLaVentana: 0)
        let baseGirada: CGFloat = 230
        for centro in stride(from: vertical.arriba, through: base, by: 20) {
            let altura = MascotaAlturaLogic.altura(centro: centro, base: base, sitio: vertical)
            let enGirado = MascotaAlturaLogic.centro(altura: altura, base: baseGirada, sitio: girado)
            #expect(enGirado >= girado.arriba && enGirado <= baseGirada)
            #expect(abs(MascotaAlturaLogic.centro(altura: altura, base: base, sitio: vertical) - centro) < 1.1)
        }
        // Una ventana tan baja que no cabe nada encima del «+»: gana su sitio de siempre.
        #expect(MascotaAlturaLogic.centro(altura: 0.1, base: 60, sitio: girado) == 60)
    }

    @Test func voiceOver_laSubeYLaBajaPorPasos() {
        var altura: Double?
        for _ in 0..<10 { altura = MascotaAlturaLogic.paso(subir: true, altura: altura, base: base, sitio: vertical) }
        #expect(abs(MascotaAlturaLogic.centro(altura: altura, base: base, sitio: vertical) - vertical.arriba) < 0.01)
        for _ in 0..<10 { altura = MascotaAlturaLogic.paso(subir: false, altura: altura, base: base, sitio: vertical) }
        #expect(altura == nil, "De vuelta abajo del todo es su sitio de siempre.")
    }

    @Test func elSentidoDelArrastre_separaAlturaYDevolver() {
        #expect(MascotaAlturaLogic.eje(CGSize(width: -3, height: 12)) == .vertical)
        #expect(MascotaAlturaLogic.eje(CGSize(width: -12, height: 3)) == .horizontal)
        #expect(MascotaAlturaLogic.eje(CGSize(width: 12, height: -12)) == .horizontal)
    }

    // MARK: - Lo que se recuerda

    @Test func seRecuerda_yElVaciadoLoBorra() throws {
        let nombre = "MascotaBurbujaYAltura-\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: nombre))
        defer { defaults.removePersistentDomain(forName: nombre) }

        #expect(AppStorage<Double?>(MascotaAlturaLogic.clave, store: defaults).wrappedValue == nil)
        AppStorage<Double?>(MascotaAlturaLogic.clave, store: defaults).wrappedValue = 0.4
        AppStorage(wrappedValue: 0, MascotaBurbujaLogic.claveMostradas, store: defaults).wrappedValue = 1
        AppStorage(wrappedValue: 0.0, MascotaBurbujaLogic.clavePrimeraVez, store: defaults).wrappedValue = 1_800_000_000
        AppStorage(wrappedValue: false, MascotaBurbujaLogic.claveEscondidaAlgunaVez, store: defaults).wrappedValue = true

        let releido = try #require(testDefaults(suiteName: nombre))
        #expect(AppStorage<Double?>(MascotaAlturaLogic.clave, store: releido).wrappedValue == 0.4)
        #expect(releido.integer(forKey: MascotaBurbujaLogic.claveMostradas) == 1)
        #expect(releido.double(forKey: MascotaBurbujaLogic.clavePrimeraVez) == 1_800_000_000)
        #expect(releido.bool(forKey: MascotaBurbujaLogic.claveEscondidaAlgunaVez))

        DataWipeService.removeUserPreferenceKeys(from: defaults)
        for clave in [MascotaAlturaLogic.clave, MascotaBurbujaLogic.claveMostradas, MascotaBurbujaLogic.clavePrimeraVez,
                      MascotaBurbujaLogic.claveEscondidaAlgunaVez] {
            #expect(defaults.object(forKey: clave) == nil, "\(clave)")
        }
    }

    private static func codigo(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }
}
