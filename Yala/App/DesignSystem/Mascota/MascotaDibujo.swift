//
//  MascotaDibujo.swift
//  Yala
//
//  El dibujo de la Gota, trazo a trazo, en un lienzo de 200 × 200 (el `viewBox` de las maquetas). Copia las coordenadas
//  de `docs/propuestas/2026-12-14-mascota-yala-fiel/fuente/formas.py` (`GOTA`, `_gota`, `CARA_GOTA`, `estado_extra`) y
//  de las caras de `docs/ux/mascota-yalitto-2.3/fuente/yalittos.py` (`_eye`, `_mouth`, `_brows`).
//
//  COMPARTIBLE CON YalaWidgets: solo SwiftUI. Pinta con `GraphicsContext` (un `Canvas` por mascota: una sola capa,
//  barata dentro de una lista).
//

import SwiftUI

/// Qué parte del lienzo se enseña.
enum MascotaEncuadre: Sendable {
    /// El lienzo entero: la Gota, su sombra y el objeto del estado. Para avatares, vacíos y bienvenida.
    case completo
    /// Solo el cuerpo, que llena el cuadro. Para el (i) y las insignias de 16–24 pt, donde el objeto no se leería.
    case cuerpo

    /// El rectángulo del lienzo de 200 × 200 que se enseña.
    var caja: CGRect {
        switch self {
        case .completo: return CGRect(x: 0, y: 0, width: 200, height: 200)
        // El cuerpo va de x 42 a 158 y de y 28 a 182: un cuadrado de 162 centrado en él.
        case .cuerpo: return CGRect(x: 19, y: 24, width: 162, height: 162)
        }
    }
}

enum MascotaDibujo {

    /// Pinta la Gota en `ctx`, que mide `lado × lado`.
    static func pintar(
        _ ctx: inout GraphicsContext,
        lado: CGFloat,
        estado: MascotaEstado,
        pose: MascotaPose,
        paleta: MascotaPaleta,
        sombra: Bool,
        encuadre: MascotaEncuadre
    ) {
        let caja = encuadre.caja
        let escala = lado / caja.width
        ctx.scaleBy(x: escala, y: escala)
        ctx.translateBy(x: -caja.minX, y: -caja.minY)

        if sombra {
            ctx.fill(Path(ellipseIn: CGRect(x: 56, y: 184.5, width: 88, height: 11)), with: .color(.black.opacity(0.16)))
        }

        // Todo el personaje: origen abajo al centro.
        var todo = ctx
        todo.translateBy(x: 100, y: 200)
        todo.translateBy(x: 0, y: pose.desplazamientoY)
        todo.scaleBy(x: pose.escalaX, y: pose.escalaY)
        todo.rotate(by: .degrees(pose.giro))
        todo.translateBy(x: -100, y: -200)

        var cuerpo = todo
        cuerpo.translateBy(x: 100, y: 200)
        cuerpo.scaleBy(x: pose.cuerpoEscalaX, y: pose.cuerpoEscalaY)
        cuerpo.translateBy(x: -100, y: -200)
        pintarCuerpo(&cuerpo, paleta: paleta)

        let principal = estado.caraPrincipal
        if estado.alternaCara, pose.caraPrincipal < 1 {
            var reposo = todo
            reposo.opacity = Double(1 - pose.caraPrincipal)
            pintarCara(&reposo, .reposo, ojosEscalaY: pose.ojosEscalaY, tinta: paleta.tinta)
        }
        if pose.caraPrincipal > 0 || !estado.alternaCara {
            var cara = todo
            cara.opacity = estado.alternaCara ? Double(pose.caraPrincipal) : 1
            pintarCara(&cara, principal, ojosEscalaY: pose.ojosEscalaY, tinta: paleta.tinta)
        }

        if encuadre == .completo {
            pintarObjeto(&ctx, estado: estado, pose: pose, paleta: paleta)
        }
    }

    /// La Gota sin sombra ni objeto, con la cara que se pida, en el lienzo de 200 × 200. Para las escenas que ponen a la Gota
    /// dentro de otro dibujo: «dormido» no lo usa ningún estado.
    static func pintarPersonaje(_ ctx: inout GraphicsContext, cara: MascotaCara, pose: MascotaPose, paleta: MascotaPaleta) {
        var todo = ctx
        todo.translateBy(x: 100, y: 200 + pose.desplazamientoY)
        todo.scaleBy(x: pose.escalaX, y: pose.escalaY)
        todo.rotate(by: .degrees(pose.giro))
        var cuerpo = todo
        cuerpo.scaleBy(x: pose.cuerpoEscalaX, y: pose.cuerpoEscalaY)
        cuerpo.translateBy(x: -100, y: -200)
        pintarCuerpo(&cuerpo, paleta: paleta)
        todo.translateBy(x: -100, y: -200)
        pintarCara(&todo, cara, ojosEscalaY: pose.ojosEscalaY, tinta: paleta.tinta)
    }

    // MARK: - Cuerpo

    /// `GOTA` de formas.py: M100 28 C115 52 158 84 158 124 C158 158 132 182 100 182 C68 182 42 158 42 124 C42 84 85 52 100 28 Z
    static let silueta: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 100, y: 28))
        p.addCurve(to: CGPoint(x: 158, y: 124), control1: CGPoint(x: 115, y: 52), control2: CGPoint(x: 158, y: 84))
        p.addCurve(to: CGPoint(x: 100, y: 182), control1: CGPoint(x: 158, y: 158), control2: CGPoint(x: 132, y: 182))
        p.addCurve(to: CGPoint(x: 42, y: 124), control1: CGPoint(x: 68, y: 182), control2: CGPoint(x: 42, y: 158))
        p.addCurve(to: CGPoint(x: 100, y: 28), control1: CGPoint(x: 42, y: 84), control2: CGPoint(x: 85, y: 52))
        p.closeSubpath()
        return p
    }()

    private static func pintarCuerpo(_ ctx: inout GraphicsContext, paleta: MascotaPaleta) {
        let c = paleta.cuerpo
        let degradado = Gradient(colors: [c.mix(with: .white, by: 0.14, in: .device), c])
        ctx.fill(silueta, with: .linearGradient(degradado, startPoint: CGPoint(x: 100, y: 28), endPoint: CGPoint(x: 100, y: 182)))

        // Sombra interior abajo a la derecha, recortada a la silueta.
        var dentro = ctx
        dentro.clip(to: silueta)
        dentro.fill(Path(ellipseIn: CGRect(x: 60, y: 144, width: 140, height: 68)),
                    with: .color(c.mix(with: .black, by: 0.24, in: .device).opacity(0.32)))

        // Brillo lateral.
        var brillo = Path()
        brillo.move(to: CGPoint(x: 60, y: 134))
        brillo.addQuadCurve(to: CGPoint(x: 71, y: 97), control: CGPoint(x: 60, y: 112))
        ctx.stroke(brillo, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: 6.5, lineCap: .round))

        // La ranura de la alcancía y su labio.
        ctx.fill(Path(roundedRect: CGRect(x: 84, y: 78, width: 32, height: 7), cornerRadius: 3.5),
                 with: .color(c.mix(with: .black, by: 0.55, in: .device)))
        var labio = Path()
        labio.move(to: CGPoint(x: 86, y: 88.5))
        labio.addQuadCurve(to: CGPoint(x: 114, y: 88.5), control: CGPoint(x: 100, y: 91.5))
        ctx.stroke(labio, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
    }

    // MARK: - Cara (CARA_GOTA: cx 100, cy 134, gap 36, w 14, h 20, boca +22, cejas -21)

    private static let caraX: CGFloat = 100
    private static let caraY: CGFloat = 134
    private static let separacion: CGFloat = 36
    private static let ojoAncho: CGFloat = 14
    private static let ojoAlto: CGFloat = 20

    private enum Ojo { case abierto, feliz, grande, arriba, derecha, sereno, cerrado }
    private enum Boca { case chica, sonrisa, o, lado, plana, ondulada }
    private enum Ceja { case curioso, pensando, uy, sereno }

    private static func partes(_ cara: MascotaCara) -> (Ojo, Boca, Ceja?) {
        switch cara {
        case .reposo: return (.abierto, .chica, nil)
        case .feliz: return (.feliz, .sonrisa, nil)
        case .curioso: return (.grande, .o, .curioso)
        case .pensando: return (.arriba, .lado, .pensando)
        case .mira: return (.derecha, .chica, nil)
        case .uy: return (.abierto, .ondulada, .uy)
        case .sereno: return (.sereno, .plana, .sereno)
        case .dormido: return (.cerrado, .chica, nil)
        }
    }

    private static func pintarCara(_ ctx: inout GraphicsContext, _ cara: MascotaCara, ojosEscalaY: CGFloat, tinta: Color) {
        let (ojo, boca, ceja) = partes(cara)
        var ojos = ctx
        ojos.translateBy(x: 0, y: caraY)
        ojos.scaleBy(x: 1, y: ojosEscalaY)
        ojos.translateBy(x: 0, y: -caraY)
        for x in [caraX - separacion / 2, caraX + separacion / 2] {
            pintarOjo(&ojos, ojo, x: x, tinta: tinta)
        }
        if let ceja { pintarCejas(&ctx, ceja, tinta: tinta) }
        pintarBoca(&ctx, boca, tinta: tinta)
    }

    private static func pintarOjo(_ ctx: inout GraphicsContext, _ ojo: Ojo, x: CGFloat, tinta: Color) {
        let y = caraY, w = ojoAncho, h = ojoAlto
        let trazo = StrokeStyle(lineWidth: 4.2, lineCap: .round)
        switch ojo {
        case .feliz:
            var p = Path()
            p.move(to: CGPoint(x: x - w * 0.62, y: y + 3))
            p.addQuadCurve(to: CGPoint(x: x + w * 0.62, y: y + 3), control: CGPoint(x: x, y: y - h * 0.62))
            ctx.stroke(p, with: .color(tinta), style: trazo)
        case .cerrado:
            var p = Path()
            p.move(to: CGPoint(x: x - w * 0.6, y: y))
            p.addQuadCurve(to: CGPoint(x: x + w * 0.6, y: y), control: CGPoint(x: x, y: y + h * 0.38))
            ctx.stroke(p, with: .color(tinta), style: trazo)
        default:
            var dx: CGFloat = 0, dy: CGFloat = 0
            if ojo == .arriba { dx = -2.5; dy = -3 }
            if ojo == .derecha { dx = 3.5; dy = 1.5 }
            let hh = h * (ojo == .grande ? 1.14 : ojo == .sereno ? 0.72 : 1)
            ctx.fill(Path(ellipseIn: CGRect(x: x + dx - w / 2, y: y + dy - hh / 2, width: w, height: hh)), with: .color(tinta))
            let r = max(1.6, w * 0.17)
            let cx = x + dx - w * 0.14, cy = y + dy - hh * 0.2
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)), with: .color(.white.opacity(0.9)))
        }
    }

    private static func pintarBoca(_ ctx: inout GraphicsContext, _ boca: Boca, tinta: Color) {
        let x = caraX, y = caraY + 22
        if boca == .o {
            ctx.fill(Path(ellipseIn: CGRect(x: x - 3.4, y: y + 2 - 4.2, width: 6.8, height: 8.4)), with: .color(tinta))
            return
        }
        var p = Path()
        switch boca {
        case .chica:
            p.move(to: CGPoint(x: -6, y: 0)); p.addQuadCurve(to: CGPoint(x: 6, y: 0), control: CGPoint(x: 0, y: 5))
        case .sonrisa:
            p.move(to: CGPoint(x: -10, y: -1)); p.addQuadCurve(to: CGPoint(x: 10, y: -1), control: CGPoint(x: 0, y: 10))
        case .plana:
            p.move(to: CGPoint(x: -6, y: 1)); p.addLine(to: CGPoint(x: 6, y: 1))
        case .ondulada:
            p.move(to: CGPoint(x: -9, y: 2))
            p.addQuadCurve(to: CGPoint(x: 0, y: 2), control: CGPoint(x: -4.5, y: -2))
            p.addQuadCurve(to: CGPoint(x: 9, y: 2), control: CGPoint(x: 4.5, y: 6))
        case .lado:
            p.move(to: CGPoint(x: -3, y: 2)); p.addQuadCurve(to: CGPoint(x: 8, y: -1), control: CGPoint(x: 3, y: 4))
        case .o:
            break
        }
        ctx.stroke(p.offsetBy(dx: x, dy: y), with: .color(tinta),
                   style: StrokeStyle(lineWidth: 3.6, lineCap: .round, lineJoin: .round))
    }

    private static func pintarCejas(_ ctx: inout GraphicsContext, _ ceja: Ceja, tinta: Color) {
        let y = caraY - 21
        let l = caraX - separacion / 2, r = caraX + separacion / 2
        let tramos: [(CGFloat, CGFloat, CGFloat, CGFloat)]
        switch ceja {
        case .curioso: tramos = [(l - 6, y + 1, l + 5, y), (r - 5, y - 5, r + 6, y - 8)]
        case .pensando: tramos = [(l - 6, y - 4, l + 5, y - 2), (r - 5, y + 1, r + 6, y + 1)]
        case .uy: tramos = [(l - 6, y + 2, l + 5, y - 3), (r - 5, y - 3, r + 6, y + 2)]
        case .sereno: tramos = [(l - 6, y + 1, l + 5, y + 1), (r - 5, y + 1, r + 6, y + 1)]
        }
        var p = Path()
        for (a, b, c, d) in tramos {
            p.move(to: CGPoint(x: a, y: b)); p.addLine(to: CGPoint(x: c, y: d))
        }
        ctx.stroke(p, with: .color(tinta), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))
    }

    // MARK: - El objeto de cada estado (`estado_extra` de formas.py)

    private static func pintarObjeto(_ ctx: inout GraphicsContext, estado: MascotaEstado, pose: MascotaPose, paleta: MascotaPaleta) {
        switch estado {
        case .reposo:
            return
        case .primerRegistro:
            var c = ctx
            c.opacity = Double(pose.papelOpacidad)
            c.translateBy(x: 0, y: pose.papelY)
            papel(&c, CGRect(x: 88, y: 8, width: 24, height: 30), radio: 4, paleta: paleta)
            lineas(&c, [(93, 18, 14), (93, 24, 10), (93, 30, 12)], ancho: 2.4, color: paleta.trazo)
        case .ayuda, .pidePermiso:
            conRebote(&ctx, centro: CGPoint(x: 166, y: 39), pose: pose) { c in
                papel(&c, CGRect(x: 146, y: 20, width: 40, height: 38), radio: 13, paleta: paleta)
                if estado == .ayuda {
                    texto(&c, "?", tamano: 24, peso: .bold, color: paleta.marca, centro: CGPoint(x: 166, y: 40))
                } else {
                    var campana = Path()
                    campana.move(to: CGPoint(x: 156, y: 46))
                    campana.addQuadCurve(to: CGPoint(x: 166, y: 30), control: CGPoint(x: 156, y: 30))
                    campana.addQuadCurve(to: CGPoint(x: 176, y: 46), control: CGPoint(x: 176, y: 30))
                    campana.addLine(to: CGPoint(x: 179, y: 51))
                    campana.addLine(to: CGPoint(x: 153, y: 51))
                    campana.closeSubpath()
                    campana.move(to: CGPoint(x: 162, y: 54))
                    campana.addQuadCurve(to: CGPoint(x: 170, y: 54), control: CGPoint(x: 166, y: 59))
                    c.stroke(campana, with: .color(paleta.marca), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))
                }
            }
        case .pensando:
            for i in 0..<3 {
                var c = ctx
                c.opacity = Double(pose.puntosOpacidad[i])
                let cx = 152 + CGFloat(i) * 13, cy = 34 + pose.puntosY[i]
                c.fill(Path(ellipseIn: CGRect(x: cx - 5, y: cy - 5, width: 10, height: 10)), with: .color(paleta.trazo))
            }
            destello(&ctx, en: CGPoint(x: 40, y: 44), escala: 0.8, pose: pose, color: paleta.chispa)
        case .sincronizando:
            var c = ctx
            let centro = CGPoint(x: 166, y: 39.5)
            c.translateBy(x: centro.x, y: centro.y)
            c.rotate(by: .degrees(pose.objetoGiro))
            c.translateBy(x: -centro.x, y: -centro.y)
            // «M150 40 a16 16 0 1 1 6 12»: un arco de 310° alrededor de (166, 39,5).
            var arco = Path()
            arco.addArc(center: centro, radius: 16, startAngle: .degrees(178.2), endAngle: .degrees(488.7), clockwise: false)
            var punta = Path()
            punta.move(to: CGPoint(x: 149, y: 51)); punta.addLine(to: CGPoint(x: 156, y: 52)); punta.addLine(to: CGPoint(x: 155, y: 45))
            let estilo = StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
            c.stroke(arco, with: .color(paleta.trazo), style: estilo)
            c.stroke(punta, with: .color(paleta.trazo), style: estilo)
        case .error, .iaNoPudo:
            conRebote(&ctx, centro: CGPoint(x: 166, y: 40), pose: pose) { c in
                let circulo = Path(ellipseIn: CGRect(x: 146, y: 20, width: 40, height: 40))
                c.fill(circulo, with: .color(paleta.papel))
                c.stroke(circulo, with: .color(paleta.bordePapel), lineWidth: 2)
                var nube = Path()
                nube.move(to: CGPoint(x: 155, y: 45))
                nube.addQuadCurve(to: CGPoint(x: 164, y: 36), control: CGPoint(x: 155, y: 36))
                nube.addQuadCurve(to: CGPoint(x: 174, y: 32), control: CGPoint(x: 167, y: 29))
                nube.addQuadCurve(to: CGPoint(x: 180, y: 41), control: CGPoint(x: 181, y: 33))
                nube.addQuadCurve(to: CGPoint(x: 184, y: 47), control: CGPoint(x: 185, y: 42))
                nube.closeSubpath()
                nube.move(to: CGPoint(x: 152, y: 54)); nube.addLine(to: CGPoint(x: 180, y: 26))
                c.stroke(nube, with: .color(paleta.trazoOscuro), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
            }
        case .presupuestoPasado:
            ctx.fill(Path(roundedRect: CGRect(x: 182, y: 60, width: 12, height: 120), cornerRadius: 6), with: .color(paleta.carril))
            ctx.fill(Path(roundedRect: CGRect(x: 182, y: 60, width: 12, height: 120), cornerRadius: 6), with: .color(paleta.cuerpo))
            conRebote(&ctx, centro: CGPoint(x: 188, y: 53), pose: pose) { c in
                c.fill(Path(roundedRect: CGRect(x: 182, y: 44, width: 12, height: 18), cornerRadius: 6), with: .color(paleta.desborde))
            }
        case .bienvenida:
            conRebote(&ctx, centro: CGPoint(x: 100, y: 54), pose: pose) { c in
                chispa(&c, en: CGPoint(x: 166, y: 38), escala: 1.1, color: paleta.chispa)
                chispa(&c, en: CGPoint(x: 34, y: 70), escala: 0.6, color: paleta.chispaSecundaria)
            }
        case .escucha:
            let altos: [CGFloat] = [10, 22, 30, 18, 8]
            for (i, alto) in altos.enumerated() {
                let h = alto * pose.ondas[i]
                ctx.fill(Path(roundedRect: CGRect(x: 150 + CGFloat(i) * 9, y: 40 - h / 2, width: 5, height: h), cornerRadius: 2.5),
                         with: .color(paleta.cuerpo))
            }
        case .propone:
            conRebote(&ctx, centro: CGPoint(x: 165, y: 34), pose: pose) { c in
                papel(&c, CGRect(x: 140, y: 14, width: 50, height: 40), radio: 8, paleta: paleta)
                lineas(&c, [(148, 26, 26), (148, 34, 20), (148, 42, 24)], ancho: 3, color: paleta.trazo)
            }
            destello(&ctx, en: CGPoint(x: 188, y: 14), escala: 0.7, pose: pose, color: paleta.chispa)
        case .loHizo:
            conRebote(&ctx, centro: CGPoint(x: 158, y: 30), pose: pose) { c in
                chispa(&c, en: CGPoint(x: 166, y: 40), escala: 1.3, color: paleta.chispa)
                chispa(&c, en: CGPoint(x: 144, y: 16), escala: 0.55, color: paleta.chispaSecundaria)
            }
        case .insigniaPro:
            conRebote(&ctx, centro: CGPoint(x: 164, y: 36), pose: pose) { c in
                c.fill(Path(roundedRect: CGRect(x: 136, y: 22, width: 56, height: 28), cornerRadius: 14), with: .color(paleta.proFondo))
                texto(&c, "PRO", tamano: 16, peso: .heavy, color: paleta.proTexto, centro: CGPoint(x: 164, y: 36))
            }
        case .cuentaSinTomarPartido:
            var c = ctx
            let centro = CGPoint(x: 166, y: 35)
            c.translateBy(x: centro.x, y: centro.y)
            c.rotate(by: .degrees(pose.objetoGiro))
            c.translateBy(x: -centro.x, y: -centro.y)
            var barras = Path()
            barras.move(to: CGPoint(x: 166, y: 16)); barras.addLine(to: CGPoint(x: 166, y: 52))
            barras.move(to: CGPoint(x: 144, y: 24)); barras.addLine(to: CGPoint(x: 188, y: 24))
            barras.move(to: CGPoint(x: 154, y: 54)); barras.addLine(to: CGPoint(x: 178, y: 54))
            c.stroke(barras, with: .color(paleta.trazoOscuro), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))
            var platos = Path()
            for x in [CGFloat(144), 188] {
                platos.move(to: CGPoint(x: x, y: 24))
                platos.addLine(to: CGPoint(x: x - 8, y: 40)); platos.addLine(to: CGPoint(x: x + 8, y: 40)); platos.closeSubpath()
            }
            c.stroke(platos, with: .color(paleta.trazoOscuro), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))
        case .cuentasClaras:
            conRebote(&ctx, centro: CGPoint(x: 166, y: 40), pose: pose) { c in
                c.fill(Path(ellipseIn: CGRect(x: 147, y: 21, width: 38, height: 38)), with: .color(paleta.exito))
                texto(&c, "0", tamano: 20, peso: .heavy, color: .white, centro: CGPoint(x: 166, y: 40))
            }
        case .invita:
            conRebote(&ctx, centro: CGPoint(x: 165, y: 39), pose: pose) { c in
                papel(&c, CGRect(x: 144, y: 24, width: 42, height: 30), radio: 5, paleta: paleta)
                var solapa = Path()
                solapa.move(to: CGPoint(x: 146, y: 27)); solapa.addLine(to: CGPoint(x: 165, y: 42)); solapa.addLine(to: CGPoint(x: 184, y: 27))
                c.stroke(solapa, with: .color(paleta.cuerpo), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))
            }
        case .hito:
            conRebote(&ctx, centro: CGPoint(x: 100, y: 64), pose: pose) { c in
                let estrellas: [(CGFloat, CGFloat, CGFloat, Color)] = [
                    (40, 40, 1.1, paleta.desborde), (164, 34, 1.3, paleta.chispaSecundaria),
                    (178, 92, 0.8, paleta.hitoRosa), (24, 96, 0.8, paleta.cuerpo),
                ]
                for (x, y, s, color) in estrellas {
                    c.fill(estrella.applying(CGAffineTransform(a: s, b: 0, c: 0, d: s, tx: x, ty: y)), with: .color(color))
                }
            }
        }
    }

    // MARK: - Piezas

    /// La chispa de cuatro puntas: la firma de «esto lo hizo Yala IA» (`chispa` de formas.py), centrada en 0,0 y de
    /// 28 × 28 a escala 1.
    static let chispaForma: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: -14))
        p.addCurve(to: CGPoint(x: 14, y: 0), control1: CGPoint(x: 2, y: -4), control2: CGPoint(x: 4, y: -2))
        p.addCurve(to: CGPoint(x: 0, y: 14), control1: CGPoint(x: 4, y: 2), control2: CGPoint(x: 2, y: 4))
        p.addCurve(to: CGPoint(x: -14, y: 0), control1: CGPoint(x: -2, y: 4), control2: CGPoint(x: -4, y: 2))
        p.addCurve(to: CGPoint(x: 0, y: -14), control1: CGPoint(x: -4, y: -2), control2: CGPoint(x: -2, y: -4))
        p.closeSubpath()
        return p
    }()

    private static let estrella: Path = {
        let puntos: [(CGFloat, CGFloat)] = [(0, -10), (3, -3), (10, 0), (3, 3), (0, 10), (-3, 3), (-10, 0), (-3, -3)]
        var p = Path()
        p.addLines(puntos.map { CGPoint(x: $0.0, y: $0.1) })
        p.closeSubpath()
        return p
    }()

    private static func chispa(_ ctx: inout GraphicsContext, en punto: CGPoint, escala: CGFloat, color: Color) {
        ctx.fill(chispaForma.applying(CGAffineTransform(a: escala, b: 0, c: 0, d: escala, tx: punto.x, ty: punto.y)), with: .color(color))
    }

    private static func destello(_ ctx: inout GraphicsContext, en punto: CGPoint, escala: CGFloat, pose: MascotaPose, color: Color) {
        var c = ctx
        c.opacity = Double(pose.destelloOpacidad)
        c.translateBy(x: punto.x, y: punto.y)
        c.rotate(by: .degrees(pose.destelloGiro))
        c.scaleBy(x: escala * pose.destelloEscala, y: escala * pose.destelloEscala)
        c.fill(chispaForma, with: .color(color))
    }

    private static func conRebote(_ ctx: inout GraphicsContext, centro: CGPoint, pose: MascotaPose, _ pinta: (inout GraphicsContext) -> Void) {
        guard pose.objetoOpacidad > 0.001 else { return }
        var c = ctx
        c.opacity = Double(pose.objetoOpacidad)
        c.translateBy(x: centro.x, y: centro.y)
        c.scaleBy(x: pose.objetoEscala, y: pose.objetoEscala)
        c.translateBy(x: -centro.x, y: -centro.y)
        pinta(&c)
    }

    private static func papel(_ ctx: inout GraphicsContext, _ rect: CGRect, radio: CGFloat, paleta: MascotaPaleta) {
        let forma = Path(roundedRect: rect, cornerRadius: radio)
        ctx.fill(forma, with: .color(paleta.papel))
        ctx.stroke(forma, with: .color(paleta.bordePapel), lineWidth: 2)
    }

    private static func lineas(_ ctx: inout GraphicsContext, _ tramos: [(CGFloat, CGFloat, CGFloat)], ancho: CGFloat, color: Color) {
        var p = Path()
        for (x, y, largo) in tramos {
            p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x + largo, y: y))
        }
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: ancho, lineCap: .round))
    }

    /// Texto del dibujo («?», «PRO», «0»): tamaño fijo, no crece con el tipo de letra porque es parte del dibujo.
    private static func texto(_ ctx: inout GraphicsContext, _ cadena: String, tamano: CGFloat, peso: Font.Weight, color: Color, centro: CGPoint) {
        // A11Y-DT: el texto es parte del dibujo de la mascota (decoración, oculta a VoiceOver) y escala con ella.
        let t = Text(verbatim: cadena).font(.system(size: tamano, weight: peso, design: .rounded)).foregroundStyle(color)
        ctx.draw(t, at: centro, anchor: .center)
    }
}
