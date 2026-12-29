//
//  MascotaAlturaLogic.swift
//  Yala
//
//  A qué altura del borde derecho queda la mascota escondida (card YAL-815). Se guarda como parte del alto de la ventana y
//  se recorta al pintar: así queda en el mismo punto en todas las pantallas y no se pierde al girar, en iPad o en el Duo.
//  Pura, para poder probarla.
//

import SwiftUI

/// La página en la que va la mascota, en coordenadas de la ventana.
struct MascotaPagina: Equatable {
    /// Lo más arriba que puede quedar el centro de la pestaña: debajo de la barra de navegación.
    var arriba: CGFloat = 0
    /// El alto de la ventana entera.
    var altoVentana: CGFloat = 0
    /// El ancho de la página.
    var ancho: CGFloat = 0

    /// El alto de una barra de navegación con su aire. El Panel pinta por debajo de la suya y su área segura solo descuenta
    /// la hora; ahí la pestaña no recibiría el dedo.
    static let barra: CGFloat = 54

    /// `pagina`: el marco del área segura de la página. `seguraDeLaVentana`: lo que tapan la hora y la isla.
    init(pagina: CGRect, seguraAbajo: CGFloat, seguraDeLaVentana: CGFloat) {
        arriba = max(pagina.minY, seguraDeLaVentana + Self.barra) + MascotaEscondibleLogic.toque.height / 2
        altoVentana = pagina.maxY + seguraAbajo
        ancho = pagina.width
    }

    init() {}
}

enum MascotaAlturaLogic {
    static let clave = "mascotaEscondidaAltura"

    /// En cuántos pasos la recorren las acciones de VoiceOver.
    static let pasos: CGFloat = 5

    enum Eje { case horizontal, vertical }

    /// El sentido de un arrastre se decide al empezar y no cambia: el vertical solo mueve la altura y el horizontal solo
    /// la devuelve.
    static func eje(_ traslacion: CGSize) -> Eje {
        abs(traslacion.height) > abs(traslacion.width) ? .vertical : .horizontal
    }

    /// Dónde queda el centro. `base` es su sitio de siempre, encima del «+», y también lo más abajo que llega: más abajo
    /// le quitaría toques al «+». Sin altura guardada, `base`.
    static func centro(altura: Double?, arrastre: CGFloat = 0, base: CGFloat, sitio: MascotaPagina) -> CGFloat {
        guard sitio.altoVentana > 0 else { return base }
        let quieto = altura.map { recortar(CGFloat($0) * sitio.altoVentana, base: base, sitio: sitio) } ?? base
        return recortar(quieto + arrastre, base: base, sitio: sitio)
    }

    /// Lo que se guarda al dejarla en `centro`. Abajo del todo es su sitio de siempre: no se guarda nada.
    static func altura(centro: CGFloat, base: CGFloat, sitio: MascotaPagina) -> Double? {
        guard sitio.altoVentana > 0, centro < base - 1 else { return nil }
        return Double(centro / sitio.altoVentana)
    }

    /// Un paso hacia arriba o hacia abajo, para VoiceOver.
    static func paso(subir: Bool, altura actual: Double?, base: CGFloat, sitio: MascotaPagina) -> Double? {
        let tramo = max(0, base - sitio.arriba) / pasos
        let nuevo = centro(altura: actual, arrastre: subir ? -tramo : tramo, base: base, sitio: sitio)
        return altura(centro: nuevo, base: base, sitio: sitio)
    }

    private static func recortar(_ y: CGFloat, base: CGFloat, sitio: MascotaPagina) -> CGFloat {
        min(base, max(min(sitio.arriba, base), y))
    }
}

extension View {
    /// Mide la página en la que flota el «+».
    func midePagina(_ alCambiar: @escaping (MascotaPagina) -> Void) -> some View {
        onGeometryChange(for: PaginaMedida.self, of: {
            PaginaMedida(marco: $0.frame(in: .global), abajo: $0.safeAreaInsets.bottom)
        }, action: { medida in
            // La hora y la isla las da la ventana: el área segura de la página ya trae sumada su barra, o no.
            let ventana = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
            alCambiar(MascotaPagina(pagina: medida.marco, seguraAbajo: medida.abajo,
                                   seguraDeLaVentana: ventana?.safeAreaInsets.top ?? 0))
        })
    }
}

private nonisolated struct PaginaMedida: Equatable, Sendable {
    let marco: CGRect
    let abajo: CGFloat
}
