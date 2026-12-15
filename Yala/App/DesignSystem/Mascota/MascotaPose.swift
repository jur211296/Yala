//
//  MascotaPose.swift
//  Yala
//
//  Cómo se mueve la Gota: la pose de cada estado en un instante, como función pura. Traduce los `@keyframes` de las
//  maquetas (`docs/ux/mascota-yalitto-2.3/yalitto.html` y `docs/propuestas/2026-12-14-mascota-yala-fiel/fuente/
//  animaciones.css`) a números, así el dibujo solo pinta y las pruebas pueden comprobar el movimiento sin pantalla.
//
//  COMPARTIBLE CON YalaWidgets: solo Foundation y CoreGraphics.
//
//  Las unidades son las del dibujo: un lienzo de 200 × 200 (el `viewBox` de las maquetas). Un `translateY(-12%)` de
//  CSS es -24 aquí.
//

import CoreGraphics
import Foundation

/// La pose de la Gota en un instante. `MascotaPose.quieta(_:)` es la de «Reducir movimiento» y la de los sitios que no
/// animan (widgets, el (i)): la cara del gesto, los objetos a la vista y nada fuera de su sitio.
struct MascotaPose: Equatable, Sendable {
    // Todo el personaje (salto, inclinación). Origen: abajo al centro (100, 200).
    var desplazamientoY: CGFloat = 0
    var escalaX: CGFloat = 1
    var escalaY: CGFloat = 1
    /// Grados; positivo inclina a la derecha.
    var giro: CGFloat = 0
    // Solo el cuerpo (respirar). Mismo origen.
    var cuerpoEscalaX: CGFloat = 1
    var cuerpoEscalaY: CGFloat = 1
    /// Parpadeo: 1 abiertos, 0,1 cerrados.
    var ojosEscalaY: CGFloat = 1
    /// Opacidad de la cara del gesto; la de reposo es `1 - caraPrincipal`.
    var caraPrincipal: CGFloat = 1
    // El objeto que acompaña al estado (la tarjeta del «?», las chispas, la píldora PRO…).
    var objetoEscala: CGFloat = 1
    var objetoOpacidad: CGFloat = 1
    /// Giro de la flecha de sincronizar o de la balanza, en grados.
    var objetoGiro: CGFloat = 0
    /// Escala vertical de cada una de las cinco barras de «escucha».
    var ondas: [CGFloat] = [1, 1, 1, 1, 1]
    /// Desplazamiento y opacidad de los tres puntos de «pensando».
    var puntosY: [CGFloat] = [0, 0, 0]
    var puntosOpacidad: [CGFloat] = [1, 1, 1]
    /// La chispa que titila («pensando», «propone»).
    var destelloEscala: CGFloat = 1
    var destelloGiro: CGFloat = 0
    var destelloOpacidad: CGFloat = 1
    /// El papelito del primer registro: cuánto bajó hacia la ranura y si se ve.
    var papelY: CGFloat = 0
    var papelOpacidad: CGFloat = 1

    /// Duración del ciclo largo de las maquetas (`--d: 4.8s`).
    static let ciclo: Double = 4.8

    /// La pose quieta: la de «Reducir movimiento». Cambia de cara (la del gesto) sin moverse.
    static func quieta(_ estado: MascotaEstado) -> MascotaPose {
        MascotaPose()
    }

    /// La pose del estado en el segundo `t` (cualquier reloj: solo cuenta el resto de cada ciclo).
    static func en(_ estado: MascotaEstado, segundo t: Double) -> MascotaPose {
        var p = MascotaPose()
        let fase = fraccion(t, Self.ciclo)

        // Parpadeo, en todos (4,4 s).
        p.ojosEscalaY = interpola(fraccion(t, 4.4), [(0, 1), (0.93, 1), (0.96, 0.1), (1, 1)])

        // La cara: los extremos del ciclo en reposo y el centro con la del gesto.
        if estado.alternaCara {
            p.caraPrincipal = interpola(fase, [(0, 0), (0.13, 0), (0.15, 1), (0.84, 1), (0.86, 0), (1, 0)])
        }

        switch estado {
        case .reposo:
            let r = suave(fraccion(t, 3.6))
            p.cuerpoEscalaX = 1 + 0.025 * r
            p.cuerpoEscalaY = 1 - 0.035 * r
        case .bienvenida, .hito, .loHizo, .cuentasClaras:
            salto(&p, fase)
            aparece(&p, fase)
        case .primerRegistro:
            salto(&p, fase)
            p.papelY = interpola(fase, [(0, -30), (0.10, -30), (0.34, 56), (0.40, 66), (1, 66)])
            p.papelOpacidad = interpola(fase, [(0, 0), (0.10, 0), (0.16, 1), (0.34, 1), (0.40, 0), (1, 0)])
        case .ayuda, .pidePermiso, .invita:
            inclina(&p, fase, grados: 7)
            aparece(&p, fase)
        case .propone:
            inclina(&p, fase, grados: 7)
            aparece(&p, fase)
            destella(&p, t)
        case .presupuestoPasado:
            p.desplazamientoY = interpola(fase, [(0, 0), (0.16, 0), (0.26, 2), (0.36, 0), (1, 0)])
            aparece(&p, fase)
        case .error, .iaNoPudo:
            hunde(&p, fase)
            aparece(&p, fase)
        case .sincronizando:
            p.giro = vaiven(t, periodo: 2.6, grados: 3)
            p.objetoGiro = CGFloat(fraccion(t, 1.6) * 360)
        case .escucha:
            inclina(&p, fase, grados: 4)
            for i in 0..<5 {
                let f = fraccion(t - Double(i) * 0.1, 1.0)
                p.ondas[i] = 0.5 + 0.7 * suave(f)
            }
        case .pensando:
            p.giro = vaiven(t, periodo: 2.6, grados: 3)
            for i in 0..<3 {
                let f = fraccion(t - Double(i) * 0.15, 1.2)
                p.puntosY[i] = interpola(f, [(0, 0), (0.3, -5), (0.6, 0), (1, 0)])
                p.puntosOpacidad[i] = interpola(f, [(0, 0.45), (0.3, 1), (0.6, 0.45), (1, 0.45)])
            }
            destella(&p, t)
        case .insigniaPro:
            p.desplazamientoY = interpola(fase, [(0, 0), (0.15, 0), (0.21, 4), (0.27, -2), (0.33, 4), (0.40, 0), (1, 0)])
            let aplasta = interpola(fase, [(0, 0), (0.15, 0), (0.21, 1), (0.27, 0), (0.33, 1), (0.40, 0), (1, 0)])
            p.escalaX = 1 + 0.03 * aplasta
            p.escalaY = 1 - 0.05 * aplasta
            aparece(&p, fase)
        case .cuentaSinTomarPartido:
            p.objetoGiro = vaiven(t, periodo: 3.6, grados: 4)
        }
        return p
    }

    // MARK: - Gestos (los @keyframes)

    /// `hop`: se agacha, salta, cae y se balancea.
    private static func salto(_ p: inout MascotaPose, _ f: Double) {
        p.desplazamientoY = interpola(f, [(0, 0), (0.17, 0), (0.26, -24), (0.34, 0), (1, 0)])
        p.escalaX = interpola(f, [(0, 1), (0.12, 1), (0.17, 1.08), (0.26, 0.95), (0.34, 1.06), (0.40, 1), (1, 1)])
        p.escalaY = interpola(f, [(0, 1), (0.12, 1), (0.17, 0.9), (0.26, 1.06), (0.34, 0.93), (0.40, 1), (1, 1)])
        p.giro = interpola(f, [(0, 0), (0.40, 0), (0.48, -7), (0.57, 6), (0.65, -3), (0.72, 0), (1, 0)])
    }

    /// `pop`: el objeto aparece con un rebote y se va al final del ciclo.
    private static func aparece(_ p: inout MascotaPose, _ f: Double) {
        p.objetoOpacidad = interpola(f, [(0, 0), (0.16, 0), (0.26, 1), (0.74, 1), (0.84, 0), (1, 0)])
        p.objetoEscala = interpola(f, [(0, 0.3), (0.16, 0.3), (0.26, 1.12), (0.32, 1), (0.74, 1), (0.84, 0.6), (1, 0.6)])
    }

    /// `lean` (7°) y `look` (4°): se inclina hacia lo que señala.
    private static func inclina(_ p: inout MascotaPose, _ f: Double, grados: CGFloat) {
        p.giro = grados * interpola(f, [(0, 0), (0.14, 0), (0.24, 1), (0.78, 1), (0.88, 0), (1, 0)])
    }

    /// `sink`: se encoge un poco, sin dramatismo.
    private static func hunde(_ p: inout MascotaPose, _ f: Double) {
        p.desplazamientoY = interpola(f, [(0, 0), (0.14, 0), (0.22, 6), (0.30, 3), (0.74, 3), (0.86, 0), (1, 0)])
        p.escalaX = interpola(f, [(0, 1), (0.14, 1), (0.22, 1.04), (0.30, 1), (1, 1)])
        p.escalaY = interpola(f, [(0, 1), (0.14, 1), (0.22, 0.92), (0.30, 0.97), (0.74, 0.97), (0.86, 1), (1, 1)])
    }

    /// `tw`: la chispa que titila (2,4 s).
    private static func destella(_ p: inout MascotaPose, _ t: Double) {
        let r = suave(fraccion(t, 2.4))
        p.destelloEscala = 0.7 + 0.4 * r
        p.destelloGiro = 20 * r
        p.destelloOpacidad = 0.6 + 0.4 * r
    }

    // MARK: - Utilidades

    /// La parte de un ciclo de `periodo` segundos en el segundo `t`, en 0..<1.
    static func fraccion(_ t: Double, _ periodo: Double) -> Double {
        let r = t.truncatingRemainder(dividingBy: periodo) / periodo
        return r < 0 ? r + 1 : r
    }

    /// Ida y vuelta suave: 0 → 1 → 0 en un ciclo (las animaciones `ease-in-out` de ida y vuelta).
    static func suave(_ f: Double) -> CGFloat {
        CGFloat((1 - cos(f * 2 * .pi)) / 2)
    }

    /// Vaivén de -grados a +grados (`sway`, `bal`).
    static func vaiven(_ t: Double, periodo: Double, grados: CGFloat) -> CGFloat {
        -grados + 2 * grados * suave(fraccion(t, periodo))
    }

    /// Interpola entre fotogramas clave `(posición 0...1, valor)` con un tramo suave entre cada par, como el `ease`
    /// por tramo de CSS.
    static func interpola(_ f: Double, _ claves: [(Double, CGFloat)]) -> CGFloat {
        guard let primera = claves.first else { return 0 }
        if f <= primera.0 { return primera.1 }
        for i in 1..<claves.count {
            let (p0, v0) = claves[i - 1]
            let (p1, v1) = claves[i]
            if f <= p1 {
                let tramo = p1 > p0 ? (f - p0) / (p1 - p0) : 1
                let s = tramo * tramo * (3 - 2 * tramo)
                return v0 + (v1 - v0) * CGFloat(s)
            }
        }
        return claves[claves.count - 1].1
    }
}
