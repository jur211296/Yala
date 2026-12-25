//
//  MascotaEsperas3Tests.swift
//  YalaTests
//
//  La Gota en el registro por voz, la foto que se lee y el aviso del banco (maquetas D1, C4, D2 y C5, card YAL-727): el gesto
//  de cada paso, dónde va la Gota según la forma de la foto, los tres estados del aviso y que nunca salgan dos a la vez.
//

import CoreGraphics
import Foundation
import SwiftUI
import Testing

@testable import Yala

@Suite(.serialized)
@MainActor
struct MascotaEsperas3Tests {

    // MARK: - La voz

    @Test
    func laVoz_piensaMientrasTranscribeYEntiende_yTraeElPapelAlPreparar() {
        typealias L = GotaDeVozYFotoLogica
        #expect(L.gestoProcesando(paso: 0) == .pensando)
        #expect(L.gestoProcesando(paso: 1) == .pensando)
        #expect(L.gestoProcesando(paso: 2) == .propone)
    }

    @Test
    func elPapel_asomaEnLaPausaDePrepararElRegistro() {
        typealias L = GotaDeVozYFotoLogica
        let pausa = Double(L.pausaAlTraerElPapel.components.seconds)
            + Double(L.pausaAlTraerElPapel.components.attoseconds) / 1e18
        #expect(MascotaEsperaPose.pose(.propone, segundo: 0, sigue: true).objetoOpacidad < 0.1, "Empieza sin él, para que se vea entrar.")
        #expect(MascotaEsperaPose.pose(.propone, segundo: pausa * 0.75, sigue: true).objetoOpacidad == 1, "Entero antes de pasar a lo entendido.")
        // Los puntos de «pensando» están desde el primer instante.
        #expect(MascotaEsperaPose.pose(.pensando, segundo: 0, sigue: true).puntosOpacidad.allSatisfy { $0 >= 0.4 })
    }

    @Test
    func laGotaDeLaVoz_tomaElSitioQueQueda_yNoBajaDelMinimo() {
        typealias L = GotaDeVozYFotoLogica
        func escucha(_ alto: CGFloat, cabecera: CGFloat = 24, _ letra: DynamicTypeSize = .large) -> CGFloat {
            L.lado(base: L.ladoEscucha, alto: alto, cabecera: cabecera, resto: L.restoEscucha, tipoDeLetra: letra)
        }
        #expect(escucha(0) == 120, "Antes de medir la hoja, su tamaño.")
        #expect(escucha(600) == 120)
        #expect(escucha(330) == 102)
        #expect(escucha(330, cabecera: 62) == L.ladoMinimo, "Con la franja de cortesía cede ella, no la frase en vivo.")
        #expect(escucha(200) == L.ladoMinimo)
        #expect(escucha(600, .accessibility1) == MascotaLado.grande)
    }

    @Test
    func loDicho_vaEntreComillas() {
        #expect(MascotaEsperas3Texto.entreComillas("café 8 soles", locale: Locale(identifier: "en")) == "“café 8 soles”")
        #expect(MascotaEsperas3Texto.entreComillas("café", locale: Locale(identifier: "ja")) == "「café」")
    }

    // MARK: - La foto

    @Test
    func laFotoDeLaMaqueta_quedaDondeLaDibujaLaMaqueta() {
        let m = FotoConGotaMedidas(imagen: CGSize(width: 1430, height: 1900))
        #expect(abs(m.foto.width - 143) < 0.01)
        #expect(abs(m.foto.minX - 44) < 3)
        #expect(abs(m.gota.x - 146) < 3)
        #expect(abs(m.gota.y - 78) < 0.01)
        #expect(abs(m.alto - 214) < 0.01)
    }

    @Test(arguments: [CGSize(width: 1430, height: 1900), CGSize(width: 400, height: 2400), CGSize(width: 4000, height: 3000),
                      CGSize(width: 3000, height: 600), CGSize(width: 1000, height: 1000), .zero])
    func laGota_siempreSeAsomaALaFoto_yElConjuntoCabe(imagen: CGSize) {
        let m = FotoConGotaMedidas(imagen: imagen)
        // El cuerpo de la Gota empieza en 42 de 200: tiene que quedar encima de la foto.
        let cuerpo = m.gota.x + FotoConGotaMedidas.ladoGota * 0.21
        #expect(cuerpo < m.foto.maxX, "La Gota no toca la foto.")
        #expect(m.foto.minX >= 0)
        #expect(m.gota.x + FotoConGotaMedidas.cuerpoHasta <= FotoConGotaMedidas.ancho)
        #expect(m.foto.minY >= 0 && m.gota.y >= -0.01, "Nada se sale por arriba.")
        #expect(abs(m.gota.y + FotoConGotaMedidas.ladoGota - m.alto) < 0.01 && m.foto.maxY < m.alto)
        if imagen != .zero {
            #expect(abs(m.foto.width / m.foto.height - imagen.width / imagen.height) < 0.001, "La foto no se deforma.")
        }
    }

    // MARK: - El aviso del banco

    @Test
    func elAviso_buscaDormida_despiertaAlLlegar_yMiraSiNoLlega() {
        typealias L = GotaDelAvisoLogica
        #expect(L.estado(buscando: true, sinLlegar: false, llego: false) == .buscando)
        #expect(L.estado(buscando: false, sinLlegar: true, llego: false) == .sinLlegar)
        #expect(L.estado(buscando: false, sinLlegar: false, llego: true) == .llego)
        #expect(L.estado(buscando: false, sinLlegar: false, llego: false) == nil)
        #expect(L.estado(buscando: true, sinLlegar: false, llego: true) == .buscando, "Un toque nuevo manda sobre «¡Llegó!».")

        #expect(BuscandoAvisoBancoView.Estado.buscando.gota.cara == .dormido)
        #expect(BuscandoAvisoBancoView.Estado.llego.gota.cara == .feliz)
        #expect(BuscandoAvisoBancoView.Estado.sinLlegar.gota.cara == .mira)
    }

    @Test
    func losTextosDelAviso_sonLosDeSuEstado() {
        typealias E = BuscandoAvisoBancoView.Estado
        #expect(E.buscando.titulo == L10n.Inbox.bankSearchTitle)
        #expect(E.llego.titulo == MascotaEsperas3Texto.avisoLlego)
        #expect(E.llego.detalle == MascotaEsperas3Texto.avisoRevisalo)
        #expect(E.sinLlegar.titulo == MascotaEsperas3Texto.avisoTodaviaNo)
        #expect(E.sinLlegar.detalle == L10n.Inbox.bankSearchMessage)
        #expect(Set([E.buscando, .llego, .sinLlegar].map(\.identificador)).count == 3)
    }

    /// Todas las combinaciones de la Bandeja: con la Gota del aviso a la vista, la que explica la pestaña se calla.
    @Test
    func nuncaDosGotas_enNingunaCombinacion() {
        typealias L = GotaDelAvisoLogica
        for hayAviso in [true, false] {
            for listaVacia in [true, false] {
                for pendientes in [true, false] {
                    for seleccion in [true, false] {
                        for hablaElVacio in [true, false] {
                            let aviso = L.seVe(hayAviso: hayAviso, listaVacia: listaVacia, vacioDePendientes: pendientes,
                                               enSeleccion: seleccion)
                            // El vacío solo habla sin aviso (`InboxView.emptyStateSpeaks`).
                            let vacio = hablaElVacio && !hayAviso && listaVacia && pendientes
                            let explica = L.explicaLaBandeja(avisoConGotaALaVista: aviso, hablaElVacio: vacio)
                            #expect([aviso, vacio, explica].filter { $0 }.count == 1, "Ni dos ni ninguna.")
                        }
                    }
                }
            }
        }
    }

    @Test
    func dormida_respiraDespacio_yLasZetasSubenYSeFunden() {
        let d = GotaEnSuBandejaEstado.dormida
        #expect(d.pose(segundo: 0).cuerpoEscalaY == 1)
        #expect(d.pose(segundo: GotaEnSuBandejaEstado.respiracion / 2).cuerpoEscalaY < 0.97)
        #expect(d.pose(segundo: 1).desplazamientoY == 0, "Dormida no salta.")
        #expect(GotaEnSuBandejaEstado.llego.pose(segundo: MascotaPose.duracionSaludo * 0.35).desplazamientoY < -10)

        let abajo = ZetaDeLaGota(0, segundo: 0.1), arriba = ZetaDeLaGota(0, segundo: 2.6)
        #expect(arriba.centro.y < abajo.centro.y)
        #expect(arriba.cuerpo > abajo.cuerpo)
        #expect(ZetaDeLaGota(0, segundo: 0).opacidad < 0.01)
        // Quieta (Reducir movimiento), las dos se ven.
        for i in 0..<2 { #expect(ZetaDeLaGota(i, segundo: ZetaDeLaGota.quieta).opacidad > 0.4) }
    }

    // MARK: - Textos

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    @Test
    func losTextos_estanEnLosDieciseisIdiomas() throws {
        let recursos = Self.raiz.appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let tabla = recursos.appendingPathComponent(idioma).appendingPathComponent("MascotaEsperas3.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma) sin la tabla")
            #expect(Set(datos.keys) == Set(MascotaEsperas3Texto.claves.map { "mascotaEsperas3.\($0)" }), "\(idioma)")
            #expect(datos.values.allSatisfy { !$0.isEmpty }, "\(idioma)")
        }
        #expect(!MascotaEsperas3Texto.avisoLlego.hasPrefix("mascotaEsperas3."), "La tabla no se carga en la app.")
    }

    // MARK: - Cableado

    private static func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    @Test(arguments: [
        ("Yala/App/Views/Image/ImageSelectionView.swift", "ImageReadingPhoto(image: image"),
        ("Yala/App/Views/Groups/Captura/GroupPhotoCaptureView.swift", "GroupCaptureReadingPhoto(image: image"),
        ("Yala/App/Views/DividirBoleta/DividirBoletaSteps.swift", "GroupCaptureReadingPhoto(image: photo"),
    ])
    func lasTresLecturas_llevanLaMismaPieza_yApagadaLaDeSiempre(ruta: String, deSiempre: String) throws {
        let vista = try Self.codigo(ruta)
        #expect(vista.contains("if appPreferences.muestraMascota(en: .ia) {\n                FotoConGota(image:"))
        #expect(vista.contains(deSiempre), "Con la mascota apagada, la pantalla de hoy.")
        #expect(vista.contains("if !appPreferences.muestraMascota(en: .ia) {\n                        ProgressView()"),
                "Con la Gota no hay ruedita.")
    }

    @Test
    func laVoz_apagadaEsLaDeSiempre_yLaPausaVaAntesDeCrearLosBorradores() throws {
        let voz = try Self.codigo("Yala/App/Views/Voice/VoiceRecordingView.swift")
        #expect(voz.contains("GotaDeEspera(estado: .escucha"))
        #expect(voz.contains("VozProcesandoConGota(paso: processingStep"))
        #expect(voz.contains("VoiceListeningOrb("))
        #expect(voz.contains("guard conGota else { return }"), "Apagada, sin espera.")
        let pausa = try #require(voz.range(of: "await dejarVerElPapel()\n            guard !Task.isCancelled else { return }"))
        let pendientes = try #require(voz.range(of: "let existingDrafts = fetchPendingDrafts()"))
        #expect(pausa.upperBound < pendientes.lowerBound, "Cancelar en la pausa no puede dejar nada en la Bandeja.")
    }

    @Test
    func laBandeja_callaALaGotaQueExplica_yElAvisoTieneSuInterruptor() throws {
        let bandeja = try Self.codigo("Yala/App/Views/Inbox/InboxView.swift")
        #expect(bandeja.contains("GotaDelAvisoLogica.explicaLaBandeja("))
        #expect(bandeja.contains("celebrarLlegadaDelAviso(mailDraftID)"))
        let aviso = try Self.codigo("Yala/App/Views/Inbox/BandejaDesdeNotificacion/BuscandoAvisoBancoView.swift")
        #expect(aviso.contains("if appPreferences.muestraMascota(en: Self.sitio)"))
        #expect(BuscandoAvisoBancoView.sitio == .vaciosErroresCarga)
        #expect(aviso.contains("ProgressView()"), "Con la mascota apagada, la rueda de hoy.")
    }
}
