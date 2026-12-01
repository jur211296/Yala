//
//  PagoLogoPropioAjusteTests.swift
//  YalaTests / LogoPropioAjusteFoto
//
//  Card `tablero-logo-propio-de-un-pago-planificado-poder-t1l9` (encargo del 30-nov-2026): la foto del logo propio se
//  ajusta antes de guardarse. Se fija (1) que el ajuste por defecto da el recorte de siempre, (2) que mover y acercar dan
//  la parte de la foto esperada, (3) que lo guardado sigue en 256 × 256 px y JPEG, (4) que la foto cubre siempre el
//  círculo, y (5) que cancelar no guarda nada.
//
//  La foto de prueba tiene cuatro cuadrantes de color: rojo arriba a la izquierda, verde arriba a la derecha, azul
//  abajo a la izquierda y amarillo abajo a la derecha. Mirar el color del centro del logo guardado dice qué parte quedó.
//

import CoreGraphics
import Foundation
import Testing
import UIKit

@testable import Yala

@Suite("Logo propio: ajustar la foto")
@MainActor
struct PagoLogoPropioAjusteTests {

    private enum Color4: Equatable { case rojo, verde, azul, amarillo, otro }

    /// Foto de `ancho` × `alto` px con los cuatro cuadrantes de color.
    private func fotoDeCuadrantes(ancho: Int = 800, alto: Int = 800) -> UIImage {
        let formato = UIGraphicsImageRendererFormat()
        formato.scale = 1
        formato.opaque = true
        let tamano = CGSize(width: ancho, height: alto)
        return UIGraphicsImageRenderer(size: tamano, format: formato).image { _ in
            let medioX = CGFloat(ancho) / 2, medioY = CGFloat(alto) / 2
            UIColor.red.setFill(); UIRectFill(CGRect(x: 0, y: 0, width: medioX, height: medioY))
            UIColor.green.setFill(); UIRectFill(CGRect(x: medioX, y: 0, width: medioX, height: medioY))
            UIColor.blue.setFill(); UIRectFill(CGRect(x: 0, y: medioY, width: medioX, height: medioY))
            UIColor.yellow.setFill(); UIRectFill(CGRect(x: medioX, y: medioY, width: medioX, height: medioY))
        }
    }

    /// El color del píxel (x, y) de un JPEG guardado.
    private func color(_ datos: Data, x: Int, y: Int) throws -> Color4 {
        let imagen = try #require(UIImage(data: datos)?.cgImage)
        var pixel = [UInt8](repeating: 0, count: 4)
        let contexto = try #require(CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        contexto.draw(imagen, in: CGRect(x: -x, y: -(imagen.height - 1 - y), width: imagen.width, height: imagen.height))
        let (r, g, b) = (Int(pixel[0]), Int(pixel[1]), Int(pixel[2]))
        switch (r > 200, g > 200, b > 200) {
        case (true, false, false): return .rojo
        case (false, true, false): return .verde
        case (false, false, true): return .azul
        case (true, true, false): return .amarillo
        default: return .otro
        }
    }

    private func guardar(_ foto: UIImage, _ ajuste: PagoLogoPropioAjuste) throws -> Data {
        try #require(PagoLogoPropioFoto.datosParaGuardar(imagen: foto, ajuste: ajuste))
    }

    // MARK: - Recorte

    @Test("Sin ajustar, el recorte es el cuadrado del centro, como antes")
    func sinAjustar_esElCuadradoDelCentro() throws {
        let foto = fotoDeCuadrantes(ancho: 1000, alto: 600)
        let recorte = PagoLogoPropioAjuste.centrado.recorte(en: CGSize(width: 1000, height: 600))
        #expect(recorte == CGRect(x: 200, y: 0, width: 600, height: 600))
        // Y da los mismos colores que el guardado de siempre, sin ajuste.
        let nuevo = try guardar(foto, .centrado)
        let deSiempre = try #require(PagoLogoPropioFoto.datosParaGuardar(imagen: foto))
        for (x, y) in [(40, 40), (215, 40), (40, 215), (215, 215)] {
            #expect(try color(nuevo, x: x, y: y) == color(deSiempre, x: x, y: y))
        }
    }

    @Test("Acercar al doble y mover a la izquierda y arriba deja el cuadrante de abajo a la derecha")
    func zoomYMover_daElCuadranteEsperado() throws {
        let foto = fotoDeCuadrantes()
        // Al doble, el círculo enseña media foto; movida medio círculo hacia arriba a la izquierda, se ve el amarillo.
        let ajuste = PagoLogoPropioAjuste(zoom: 2, desplazamiento: CGSize(width: -0.5, height: -0.5))
        #expect(ajuste.recorte(en: CGSize(width: 800, height: 800)) == CGRect(x: 400, y: 400, width: 400, height: 400))
        let datos = try guardar(foto, ajuste)
        for (x, y) in [(20, 20), (128, 128), (236, 236)] {
            #expect(try color(datos, x: x, y: y) == .amarillo, "píxel (\(x), \(y))")
        }
    }

    @Test("Al doble y hacia la derecha y arriba deja el cuadrante de abajo a la izquierda")
    func zoomYMover_otroCuadrante() throws {
        let datos = try guardar(fotoDeCuadrantes(),
                                PagoLogoPropioAjuste(zoom: 2, desplazamiento: CGSize(width: 0.5, height: -0.5)))
        #expect(try color(datos, x: 128, y: 128) == .azul)
    }

    @Test("Lo guardado sigue siendo 256 × 256 px en JPEG")
    func loGuardado_256YJPEG() throws {
        let datos = try guardar(fotoDeCuadrantes(ancho: 1024, alto: 700),
                                PagoLogoPropioAjuste(zoom: 3, desplazamiento: CGSize(width: 0.2, height: 0.1)))
        let imagen = try #require(UIImage(data: datos)?.cgImage)
        #expect(imagen.width == 256 && imagen.height == 256)
        #expect(datos.starts(with: [0xFF, 0xD8, 0xFF]), "no es JPEG")
    }

    // MARK: - Límites

    @Test("La foto cubre siempre el círculo: el desplazamiento no deja borde vacío")
    func desplazamientoLimitado() {
        let foto = CGSize(width: 800, height: 800)
        // Sin acercar, una foto cuadrada no se puede mover.
        let quieto = PagoLogoPropioAjuste(zoom: 1, desplazamiento: CGSize(width: 0.4, height: -0.3)).limitado(a: foto)
        #expect(quieto.desplazamiento == .zero)
        // Al doble, como mucho medio círculo.
        let lejos = PagoLogoPropioAjuste(zoom: 2, desplazamiento: CGSize(width: 3, height: -3)).limitado(a: foto)
        #expect(lejos.desplazamiento == CGSize(width: 0.5, height: -0.5))
        // El recorte nunca sale de la foto.
        let recorte = lejos.recorte(en: foto)
        #expect(recorte.minX >= 0 && recorte.minY >= 0 && recorte.maxX <= 800 && recorte.maxY <= 800)
    }

    @Test("El zoom se queda entre 1 y 4")
    func zoomLimitado() {
        let foto = CGSize(width: 800, height: 600)
        #expect(PagoLogoPropioAjuste().conZoom(9, foto: foto).zoom == PagoLogoPropioAjuste.zoomMaximo)
        #expect(PagoLogoPropioAjuste().conZoom(0.2, foto: foto).zoom == PagoLogoPropioAjuste.zoomMinimo)
    }

    @Test("Una foto apaisada se puede mover a los lados sin acercar, y no arriba ni abajo")
    func apaisada_semueveALosLados() {
        let foto = CGSize(width: 1000, height: 500)
        let movida = PagoLogoPropioAjuste().moviendo(CGSize(width: 1000, height: 1000), circulo: 300, foto: foto)
        #expect(movida.desplazamiento.width == 0.5)
        #expect(movida.desplazamiento.height == 0)
        #expect(movida.recorte(en: foto) == CGRect(x: 0, y: 0, width: 500, height: 500))
    }

    @Test("Lo que se pinta en el círculo es lo que se guarda")
    func loQueSeVe_esLoQueSeGuarda() {
        let foto = CGSize(width: 1200, height: 900)
        let ajuste = PagoLogoPropioAjuste(zoom: 2.5, desplazamiento: CGSize(width: -0.3, height: 0.2))
        let circulo: CGFloat = 300
        let marco = ajuste.marcoDeLaFoto(foto, circulo: circulo)
        let recorte = ajuste.recorte(en: foto)
        let escala = marco.width / foto.width
        // El origen del círculo (0, 0) cae en la esquina del recorte, y su lado en el lado del recorte.
        #expect(abs(-marco.minX / escala - recorte.minX) < 0.001)
        #expect(abs(-marco.minY / escala - recorte.minY) < 0.001)
        #expect(abs(circulo / escala - recorte.width) < 0.001)
    }

    // MARK: - Cancelar

    @Test("Cancelar no cambia nada del pago; «Usar» deja la foto y el logo en «sin logo»")
    func cancelarNoGuarda() {
        #expect(PagoLogoPropioAjusteDesenlace.cancelado.cambios == nil)
        let datos = Data([0xFF, 0xD8, 0xFF, 0x01])
        let cambios = PagoLogoPropioAjusteDesenlace.usar(datos).cambios
        #expect(cambios?.customLogoData == datos)
        #expect(cambios?.brandLogoID == SubscriptionBrandCatalog.noneID)
    }

    @Test("El selector solo escribe la foto a través del desenlace de la pantalla de ajuste")
    func selector_guardaSoloAlUsar() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let code = try String(
            contentsOf: root.appendingPathComponent("Yala/App/Views/Planning/MerchantLogoPicker.swift"), encoding: .utf8)
        // La foto ya no se guarda al elegirla: pasa por la pantalla de ajuste.
        #expect(code.contains("PagoLogoPropioAjusteView("))
        #expect(!code.contains("customLogoData = stored"), "la foto se guarda sin pasar por el ajuste")
        // La única escritura de una foto nueva sale de `cambios`, que es `nil` al cancelar.
        let escrituras = code.components(separatedBy: "customLogoData = ").count - 1
        let quitar = code.components(separatedBy: "customLogoData = nil").count - 1
        #expect(escrituras - quitar == 1)
        #expect(code.contains("customLogoData = cambios.customLogoData"))
    }
}
