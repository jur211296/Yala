//
//  PagoLogoPropioAjuste.swift
//  Yala
//
//  Ajustar la foto del logo propio antes de guardarla (pedido de Jürgen del 30-nov-2026: «al meter un logo con imagen,
//  no permite redimensionar y vista previa»). Antes la foto se recortaba sola al cuadrado del centro y se guardaba al
//  elegirla. Ahora la persona la mueve y la acerca dentro del círculo, y solo «Usar» la guarda.
//
//  Esta es la parte pura: dónde cae el recorte dentro de la foto para un ajuste dado. La pantalla pinta la foto con la
//  MISMA cuenta (`marcoDeLaFoto`), así que lo que se ve en el círculo es lo que se guarda.
//
//  El ajuste no depende del tamaño de la pantalla: el desplazamiento se mide en lados del círculo (0,1 = una décima del
//  círculo), y el zoom, sobre la foto que ya llena el círculo (1 = el lado corto de la foto cabe justo).
//

import CoreGraphics
import UIKit

nonisolated struct PagoLogoPropioAjuste: Equatable, Sendable {

    /// Cuánto se acerca la foto: 1 = el lado corto llena el círculo (lo de antes).
    var zoom: CGFloat = 1
    /// Cuánto se movió el centro de la foto respecto del centro del círculo, en lados del círculo.
    var desplazamiento: CGSize = .zero

    /// Hasta dónde se acerca: cuatro veces. Con la foto leída a 1.024 px (`PagoLogoPropioFoto.ladoDeLectura`), el
    /// recorte más cercano de una foto cuadrada sigue teniendo los 256 px que se guardan.
    static let zoomMaximo: CGFloat = 4
    static let zoomMinimo: CGFloat = 1

    /// El recorte de antes: el cuadrado del centro, sin acercar.
    static let centrado = PagoLogoPropioAjuste()

    /// El mismo ajuste, con el zoom en su rango y la foto cubriendo siempre el círculo entero: no queda borde vacío
    /// dentro del logo.
    func limitado(a foto: CGSize) -> PagoLogoPropioAjuste {
        let z = min(max(zoom, Self.zoomMinimo), Self.zoomMaximo)
        let corto = min(foto.width, foto.height)
        guard corto > 0 else { return Self.centrado }
        // La foto, en lados del círculo, mide (ancho / corto) × zoom; lo que sobra a cada lado es lo que se puede mover.
        let holguraX = max(0, (foto.width / corto * z - 1) / 2)
        let holguraY = max(0, (foto.height / corto * z - 1) / 2)
        return PagoLogoPropioAjuste(
            zoom: z,
            desplazamiento: CGSize(
                width: min(max(desplazamiento.width, -holguraX), holguraX),
                height: min(max(desplazamiento.height, -holguraY), holguraY)))
    }

    /// El cuadrado de la foto (en sus píxeles) que queda dentro del círculo.
    func recorte(en foto: CGSize) -> CGRect {
        let ajuste = limitado(a: foto)
        let corto = min(foto.width, foto.height)
        guard corto > 0 else { return .zero }
        let lado = corto / ajuste.zoom
        // Un lado del círculo son `lado` píxeles de la foto: mover la foto a la derecha deja ver lo de su izquierda.
        let centroX = foto.width / 2 - ajuste.desplazamiento.width * lado
        let centroY = foto.height / 2 - ajuste.desplazamiento.height * lado
        return CGRect(x: centroX - lado / 2, y: centroY - lado / 2, width: lado, height: lado)
    }

    /// Dónde se pinta la foto entera, en puntos, para un círculo de lado `circulo` con origen en su esquina: la vista
    /// usa este marco y por eso enseña justo `recorte(en:)`.
    func marcoDeLaFoto(_ foto: CGSize, circulo: CGFloat) -> CGRect {
        let ajuste = limitado(a: foto)
        let corto = min(foto.width, foto.height)
        guard corto > 0, circulo > 0 else { return .zero }
        let escala = circulo / corto * ajuste.zoom
        let ancho = foto.width * escala
        let alto = foto.height * escala
        return CGRect(
            x: (circulo - ancho) / 2 + ajuste.desplazamiento.width * circulo,
            y: (circulo - alto) / 2 + ajuste.desplazamiento.height * circulo,
            width: ancho, height: alto)
    }

    /// El ajuste tras arrastrar `traslado` puntos sobre un círculo de lado `circulo`, ya limitado.
    func moviendo(_ traslado: CGSize, circulo: CGFloat, foto: CGSize) -> PagoLogoPropioAjuste {
        guard circulo > 0 else { return self }
        var nuevo = self
        nuevo.desplazamiento.width += traslado.width / circulo
        nuevo.desplazamiento.height += traslado.height / circulo
        return nuevo.limitado(a: foto)
    }

    /// El ajuste con otro zoom, ya limitado. El centro de lo que se ve se queda donde estaba.
    func conZoom(_ nuevoZoom: CGFloat, foto: CGSize) -> PagoLogoPropioAjuste {
        let actual = limitado(a: foto)
        let z = min(max(nuevoZoom, Self.zoomMinimo), Self.zoomMaximo)
        let factor = z / actual.zoom
        return PagoLogoPropioAjuste(
            zoom: z,
            desplazamiento: CGSize(width: actual.desplazamiento.width * factor,
                                   height: actual.desplazamiento.height * factor))
        .limitado(a: foto)
    }
}

// MARK: - Lo que se guarda

extension PagoLogoPropioFoto {

    /// La foto que se guarda con el recorte elegido: el cuadrado de `ajuste`, en 256 × 256 px y JPEG, como siempre.
    /// `nil` si la imagen no tiene píxeles.
    nonisolated static func datosParaGuardar(imagen: UIImage, ajuste: PagoLogoPropioAjuste) -> Data? {
        guard let cg = imagen.cgImage else { return nil }
        let foto = CGSize(width: cg.width, height: cg.height)
        guard foto.width > 0, foto.height > 0 else { return nil }
        let recorte = ajuste.recorte(en: foto)
        let destino = CGSize(width: lado, height: lado)
        let escala = destino.width / recorte.width
        let formato = UIGraphicsImageRendererFormat()
        formato.scale = 1
        formato.opaque = true
        let reducida = UIGraphicsImageRenderer(size: destino, format: formato).image { contexto in
            // Fondo blanco: una foto con transparencia (un PNG) no sale negra en el JPEG.
            UIColor.white.setFill()
            contexto.fill(CGRect(origin: .zero, size: destino))
            UIImage(cgImage: cg).draw(in: CGRect(
                x: -recorte.minX * escala, y: -recorte.minY * escala,
                width: foto.width * escala, height: foto.height * escala))
        }
        return reducida.jpegData(compressionQuality: calidad)
    }
}

// MARK: - Qué cambia en el pago

/// Cómo termina la pantalla de ajuste: con «Cancelar» no se guarda nada; con «Usar», la foto recortada.
enum PagoLogoPropioAjusteDesenlace: Equatable, Sendable {
    case cancelado
    case usar(Data)

    /// Lo que se escribe en el pago, o `nil` si no se toca nada. Con foto, `brandLogoID` pasa a «sin logo» para que una
    /// versión vieja enseñe el icono por defecto (la regla del selector).
    var cambios: (customLogoData: Data, brandLogoID: String)? {
        switch self {
        case .cancelado: return nil
        case .usar(let datos): return (datos, SubscriptionBrandCatalog.noneID)
        }
    }
}
