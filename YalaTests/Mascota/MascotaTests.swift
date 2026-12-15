//
//  MascotaTests.swift
//  YalaTests
//
//  La mascota «Yala IA» (pieza 1, card YAL-447): cada estado se pinta, los interruptores apagan lo que dicen,
//  «Reducir movimiento» no anima y el tope de 64 pt con texto grande la esconde.
//

import CoreGraphics
import Foundation
import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite
struct MascotaTests {

    // MARK: - Cada estado se puede pintar

    /// Pinta la Gota en un lienzo de `lado` y devuelve la imagen.
    private func pintar(_ estado: MascotaEstado, pose: MascotaPose, lado: CGFloat = 64, encuadre: MascotaEncuadre = .completo) -> CGImage? {
        let vista = Canvas { ctx, _ in
            MascotaDibujo.pintar(&ctx, lado: lado, estado: estado, pose: pose, paleta: .maqueta, sombra: true, encuadre: encuadre)
        }
        .frame(width: lado, height: lado)
        let renderer = ImageRenderer(content: vista)
        renderer.scale = 2
        return renderer.cgImage
    }

    /// Los bytes RGBA de una imagen, para contar y comparar.
    private func bytes(_ imagen: CGImage) -> [UInt8] {
        let ancho = imagen.width, alto = imagen.height
        var datos = [UInt8](repeating: 0, count: ancho * alto * 4)
        let espacio = CGColorSpaceCreateDeviceRGB()
        datos.withUnsafeMutableBytes { puntero in
            guard let ctx = CGContext(data: puntero.baseAddress, width: ancho, height: alto, bitsPerComponent: 8,
                                      bytesPerRow: ancho * 4, space: espacio,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.draw(imagen, in: CGRect(x: 0, y: 0, width: ancho, height: alto))
        }
        return datos
    }

    private func pixelesPintados(_ imagen: CGImage) -> Int {
        let b = bytes(imagen)
        return stride(from: 3, to: b.count, by: 4).filter { b[$0] > 0 }.count
    }

    @Test(arguments: MascotaEstado.allCases)
    func cadaEstado_sePintaQuietoYEnTodoSuCiclo(_ estado: MascotaEstado) throws {
        let quieta = try #require(pintar(estado, pose: .quieta(estado)))
        // El cuerpo solo (116 × 154 de 200 a 64 pt y escala 2) ya son miles de píxeles.
        #expect(pixelesPintados(quieta) > 3_000, "\(estado) quieta salió vacía")
        for decima in 0..<48 {
            let pose = MascotaPose.en(estado, segundo: Double(decima) / 10)
            let imagen = try #require(pintar(estado, pose: pose))
            #expect(pixelesPintados(imagen) > 3_000, "\(estado) en \(Double(decima) / 10) s salió vacía")
        }
    }

    @Test
    func cadaEstadoQuieto_seDistingueDeLosDemas() throws {
        var vistas: [MascotaEstado: [UInt8]] = [:]
        for estado in MascotaEstado.allCases {
            vistas[estado] = bytes(try #require(pintar(estado, pose: .quieta(estado), lado: 96)))
        }
        // «Error sin culpar» y «Yala IA no pudo» son el mismo dibujo en las maquetas (cara «uy» y nube tachada): lo que
        // cambia es quién falló, y eso lo dice el texto. Es el único par igual, a propósito.
        let mismoDibujo: Set<MascotaEstado> = [.error, .iaNoPudo]
        #expect(vistas[.error] == vistas[.iaNoPudo])
        for a in MascotaEstado.allCases {
            for b in MascotaEstado.allCases where a.rawValue < b.rawValue && !(mismoDibujo.contains(a) && mismoDibujo.contains(b)) {
                #expect(vistas[a] != vistas[b], "\(a) y \(b) se pintan igual")
            }
        }
    }

    @Test
    func elEncuadreDelCuerpo_llenaMasElCuadroQueElCompleto() throws {
        let completo = try #require(pintar(.reposo, pose: .quieta(.reposo), lado: 22))
        let cuerpo = try #require(pintar(.reposo, pose: .quieta(.reposo), lado: 22, encuadre: .cuerpo))
        #expect(pixelesPintados(cuerpo) > pixelesPintados(completo))
    }

    @Test
    func sonDieciochoEstados_conSuCaraDelGesto() {
        #expect(MascotaEstado.allCases.count == 18)
        #expect(MascotaEstado.presupuestoPasado.caraPrincipal == .sereno)
        #expect(MascotaEstado.iaNoPudo.caraPrincipal == .uy)
        #expect(MascotaEstado.reposo.caraPrincipal == .reposo)
        #expect(!MascotaEstado.pensando.alternaCara)
        #expect(MascotaEstado.loHizo.esDeLaIA && !MascotaEstado.cuentasClaras.esDeLaIA)
    }

    // MARK: - Se mueve, y con «Reducir movimiento» no

    @Test(arguments: MascotaEstado.allCases)
    func cadaEstadoAnimado_cambiaDePoseEnSuCiclo(_ estado: MascotaEstado) {
        let poses = (0..<48).map { MascotaPose.en(estado, segundo: Double($0) / 10) }
        #expect(Set(poses.map(\.ojosEscalaY)).count > 1, "\(estado) no parpadea")
        let sinParpadeo = poses.map { p -> MascotaPose in var q = p; q.ojosEscalaY = 1; return q }
        #expect(Set(sinParpadeo.map { String(describing: $0) }).count > 1, "\(estado) no se mueve")
    }

    @Test
    func conReducirMovimiento_noAnimaAunqueSePida() {
        #expect(!MascotaGota.anima(pedida: true, permitida: true, reducirMovimiento: true))
        #expect(!MascotaGota.anima(pedida: true, permitida: false, reducirMovimiento: false))
        #expect(!MascotaGota.anima(pedida: false, permitida: true, reducirMovimiento: false))
        #expect(MascotaGota.anima(pedida: true, permitida: true, reducirMovimiento: false))
    }

    @Test(arguments: MascotaEstado.allCases)
    func laPoseQuieta_tieneLaCaraDelGestoYNadaFueraDeSuSitio(_ estado: MascotaEstado) {
        let quieta = MascotaPose.quieta(estado)
        #expect(quieta == MascotaPose())
        #expect(quieta.caraPrincipal == 1)
        #expect(quieta.giro == 0 && quieta.desplazamientoY == 0 && quieta.objetoOpacidad == 1)
    }

    // MARK: - Interruptores

    @Test(arguments: MascotaSitio.allCases)
    func conLaMaestraApagada_noSaleEnNingunSitio(_ sitio: MascotaSitio) {
        #expect(!MascotaReglas.muestra(en: sitio, maestra: false, vaciosErroresCarga: true, presupuestosHitos: true, grupos: true))
        #expect(MascotaReglas.muestra(en: sitio, maestra: true, vaciosErroresCarga: true, presupuestosHitos: true, grupos: true))
    }

    @Test
    func cadaInterruptorPorSitio_apagaSoloElSuyo() {
        func muestra(_ sitio: MascotaSitio, vacios: Bool = true, presupuestos: Bool = true, grupos: Bool = true) -> Bool {
            MascotaReglas.muestra(en: sitio, maestra: true, vaciosErroresCarga: vacios, presupuestosHitos: presupuestos, grupos: grupos)
        }
        for sitio in MascotaSitio.allCases {
            #expect(muestra(sitio, vacios: false) == (sitio != .vaciosErroresCarga))
            #expect(muestra(sitio, presupuestos: false) == (sitio != .presupuestosHitos))
            #expect(muestra(sitio, grupos: false) == (sitio != .grupos))
        }
        // La IA misma no se apaga por sitio.
        #expect(muestra(.ia, vacios: false, presupuestos: false, grupos: false))
    }

    @Test
    func lasPreferencias_vienenEncendidas_seGuardan_yApaganLoQueDicen() throws {
        let defaults = try #require(testDefaults(suiteName: "MascotaTests.\(UUID().uuidString)"))
        let prefs = AppPreferences(defaults: defaults)
        #expect(prefs.mascotaVisible && prefs.mascotaEnVacios && prefs.mascotaEnPresupuestos && prefs.mascotaEnGrupos)
        #expect(MascotaSitio.allCases.allSatisfy { prefs.muestraMascota(en: $0) })

        prefs.mascotaEnGrupos = false
        #expect(!prefs.muestraMascota(en: .grupos))
        #expect(prefs.muestraMascota(en: .vaciosErroresCarga) && prefs.muestraMascota(en: .ia))

        prefs.mascotaVisible = false
        #expect(MascotaSitio.allCases.allSatisfy { !prefs.muestraMascota(en: $0) })

        let releida = AppPreferences(defaults: defaults)
        #expect(!releida.mascotaVisible && !releida.mascotaEnGrupos && releida.mascotaEnVacios)

        // «Vaciar datos» borra las claves y vuelven encendidas.
        DataWipeService.removeUserPreferenceKeys(from: defaults)
        let deFabrica = AppPreferences(defaults: defaults)
        #expect(deFabrica.mascotaVisible && deFabrica.mascotaEnGrupos)
    }

    // MARK: - Tamaño y texto grande

    @Test
    func enUso_nuncaPasaDe64() {
        for tamano in DynamicTypeSize.allCases {
            for base in [MascotaLado.chico, MascotaLado.mediano, MascotaLado.grande] {
                if let lado = MascotaReglas.ladoVisible(base: base, contexto: .uso, tipoDeLetra: tamano) {
                    #expect(lado <= MascotaReglas.topeEnUso, "\(base) a \(tamano) mide \(lado)")
                }
            }
        }
        #expect(MascotaReglas.ladoVisible(base: MascotaLado.grande, contexto: .uso, tipoDeLetra: .large) == 64)
    }

    @Test
    func conTextoGrande_siNoCabeEn64_seEsconde() {
        #expect(MascotaReglas.ladoVisible(base: MascotaLado.chico, contexto: .uso, tipoDeLetra: .large) == MascotaLado.chico)
        #expect(MascotaReglas.ladoVisible(base: MascotaLado.chico, contexto: .uso, tipoDeLetra: .accessibility1) != nil)
        #expect(MascotaReglas.ladoVisible(base: MascotaLado.chico, contexto: .uso, tipoDeLetra: .accessibility3) == nil)
        #expect(MascotaReglas.ladoVisible(base: MascotaLado.mediano, contexto: .uso, tipoDeLetra: .accessibility1) == nil)
        // Sin tamaño de accesibilidad se topa, no se esconde.
        #expect(MascotaReglas.ladoVisible(base: MascotaLado.mediano, contexto: .uso, tipoDeLetra: .xxxLarge) == 64)
    }

    @Test
    func enLaBienvenida_yEnElCirculoDelInfo_noCambiaConElTexto() {
        #expect(MascotaReglas.ladoVisible(base: MascotaLado.grande, contexto: .bienvenida, tipoDeLetra: .accessibility5) == MascotaLado.grande)
        #expect(MascotaReglas.ladoVisible(base: 17.6, contexto: .uso, tipoDeLetra: .accessibility5, creceConTexto: false) == 17.6)
    }

    // MARK: - Textos

    @Test
    func losTextos_estanEnLosDieciseisIdiomas() throws {
        let recursos = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let tabla = recursos.appendingPathComponent(idioma).appendingPathComponent("Mascota.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma) sin Mascota.strings")
            #expect(datos["mascota.nombre"] == "Yala IA", "\(idioma): el nombre no se traduce")
            #expect((datos["mascota.chispa"] ?? "").contains("Yala IA"), "\(idioma) sin la chispa")
        }
    }
}
