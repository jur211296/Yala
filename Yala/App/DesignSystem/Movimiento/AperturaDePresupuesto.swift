//
//  AperturaDePresupuesto.swift
//  Yala
//
//  Abrir un presupuesto (YAL-29, opción C): en el iPhone la tarjeta se expande hasta ser el detalle y, al volver, se recoge
//  en su sitio. Sigue siendo el mismo empuje de siempre, con su barra de pestañas y su gesto de volver.
//
//  Por qué no basta `.navigationTransition(.zoom)`: Planificación es un `ListDetailSplit`, y plegado en la pila SwiftUI no
//  le pasa la transición a UIKit (medido el 2026-12-28, iOS 27.2: la pantalla empujada llega con `preferredTransition` a
//  `nil`, y el empuje desliza). Así que, mientras dura el empuje, se intercala un delegado delante del de SwiftUI:
//  - la ida la anima Yala (`ExpansionDeTarjeta`): cuando la pila pregunta cómo animar, ya es tarde para el zoom del sistema;
//  - la vuelta es el zoom del sistema, con sus gestos: para entonces la pantalla sí lleva su transición.
//  Si algo de esto deja de encajar en otra versión de iOS, el presupuesto se abre deslizando, como antes.
//
//  En ventana ancha no actúa: el presupuesto se abre en su columna.
//

import SwiftUI
import UIKit

@MainActor
enum AperturaDePresupuesto {
    /// La tarjeta tocada va a empujar su detalle.
    static func preparar(desde tarjeta: TarjetaQueSeAbre.Vista) {
        guard let pila = tarjeta.pila, tarjeta.enPilaPlegada else { return }
        DelegadoDeApertura.intercalar(en: pila, tarjeta: tarjeta)
    }
}

/// Se pone delante del delegado de SwiftUI mientras dura un empuje. Lo que no entiende se lo pasa.
private final class DelegadoDeApertura: NSObject, UINavigationControllerDelegate {
    private weak var original: (any UINavigationControllerDelegate)?
    private weak var pila: UINavigationController?
    private weak var tarjeta: TarjetaQueSeAbre.Vista?

    /// `UINavigationController.delegate` es débil: alguien tiene que retenerlo mientras actúa.
    private static var activo: DelegadoDeApertura?

    static func intercalar(en pila: UINavigationController, tarjeta: TarjetaQueSeAbre.Vista) {
        activo?.retirar()
        let nuevo = DelegadoDeApertura()
        nuevo.original = pila.delegate
        nuevo.pila = pila
        nuevo.tarjeta = tarjeta
        activo = nuevo
        pila.delegate = nuevo
        Task { @MainActor [weak nuevo] in
            // El toque no empujó nada (se canceló): no se queda puesto.
            do { try await Task.sleep(for: .seconds(1)) } catch { /* se retira igual */ }
            nuevo?.retirar()
        }
    }

    private func retirar() {
        if let pila, pila.delegate === self { pila.delegate = original }
        if Self.activo === self { Self.activo = nil }
    }

    override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || (original?.responds(to: selector) ?? false)
    }

    override func forwardingTarget(for selector: Selector!) -> Any? {
        original?.responds(to: selector) == true ? original : super.forwardingTarget(for: selector)
    }

    func navigationController(
        _ pila: UINavigationController, animationControllerFor operacion: UINavigationController.Operation,
        from origen: UIViewController, to destino: UIViewController
    ) -> (any UIViewControllerAnimatedTransitioning)? {
        if let suya = original?.navigationController?(
            pila, animationControllerFor: operacion, from: origen, to: destino) { return suya }
        guard operacion == .push, let tarjeta, tarjeta.window != nil else { return nil }
        let opciones = UIViewController.Transition.ZoomOptions()
        // El zoom del sistema también se cierra tirando hacia abajo. El detalle se desplaza, y antes ese gesto no cerraba nada:
        // se queda solo el de siempre, de lado.
        opciones.interactiveDismissShouldBegin = { $0.willBegin && abs($0.velocity.dx) > abs($0.velocity.dy) }
        destino.preferredTransition = .zoom(options: opciones) { [weak tarjeta] _ in tarjeta }
        return ExpansionDeTarjeta(tarjeta: tarjeta)
    }

    func navigationController(
        _ pila: UINavigationController, didShow pantalla: UIViewController, animated: Bool
    ) {
        original?.navigationController?(pila, didShow: pantalla, animated: animated)
        retirar()
    }
}

/// La tarjeta crece hasta ser la pantalla: el detalle sale recortado a su forma, con lo que la tarjeta enseñaba encima, que
/// se funde enseguida.
private final class ExpansionDeTarjeta: NSObject, UIViewControllerAnimatedTransitioning {
    private let tarjeta: TarjetaQueSeAbre.Vista

    init(tarjeta: TarjetaQueSeAbre.Vista) { self.tarjeta = tarjeta }

    func transitionDuration(using contexto: (any UIViewControllerContextTransitioning)?) -> TimeInterval {
        Movimiento.duracionDeExpansion
    }

    func animateTransition(using contexto: any UIViewControllerContextTransitioning) {
        guard let detalle = contexto.view(forKey: .to), let pantalla = contexto.viewController(forKey: .to) else {
            return contexto.completeTransition(false)
        }
        let campo = contexto.containerView
        let final = contexto.finalFrame(for: pantalla)
        let sitio = tarjeta.convert(tarjeta.bounds, to: campo)
        let velo = UIView(frame: campo.bounds)
        velo.backgroundColor = .black
        velo.alpha = 0
        campo.addSubview(velo)
        // El recorte va en una vista de fuera y no en la del detalle: es de SwiftUI, y UIKit avisa si se le cuelga algo.
        let lente = UIView(frame: final)
        campo.addSubview(lente)
        detalle.frame = lente.bounds
        lente.addSubview(detalle)
        lente.layoutIfNeeded()

        let salida = SalidaDeTarjeta(tarjeta: sitio, pantalla: final, bajoLaBarra: detalle.safeAreaInsets.top)
        let recorte = UIView(frame: salida.recorte)
        recorte.backgroundColor = .black
        recorte.layer.cornerCurve = .continuous
        recorte.layer.cornerRadius = tarjeta.layer.cornerRadius / salida.escala
        lente.mask = recorte
        lente.transform = salida.transformacion
        let foto = tarjeta.foto()
        if let foto {
            foto.frame = sitio
            campo.addSubview(foto)
        }

        // La curva de la pantalla, para que las esquinas no se cuadren por el camino. Un iPhone con botón no la tiene.
        let esquina: CGFloat = (campo.window?.safeAreaInsets.bottom ?? 0) > 0 ? 44 : 0
        let crecer = UIViewPropertyAnimator(
            duration: Movimiento.duracionDeExpansion, dampingRatio: Movimiento.amortiguacionDeExpansion
        ) {
            lente.transform = .identity
            recorte.frame = lente.bounds
            recorte.layer.cornerRadius = esquina
            velo.alpha = 0.16
            foto?.frame = CGRect(x: final.minX, y: final.minY + detalle.safeAreaInsets.top, width: final.width,
                                 height: sitio.height / salida.escala)
        }
        crecer.addCompletion { _ in
            campo.addSubview(detalle)
            detalle.frame = final
            lente.removeFromSuperview()
            velo.removeFromSuperview()
            foto?.removeFromSuperview()
            contexto.completeTransition(!contexto.transitionWasCancelled)
        }
        crecer.startAnimation()
        UIView.animate(withDuration: 0.14, delay: 0, options: .curveEaseOut) { foto?.alpha = 0 }
    }
}

/// De dónde sale el detalle: encogido al ancho de la tarjeta y recortado a su alto, empezando bajo la barra, para que lo
/// primero que asome sea su contenido y no una barra vacía. Cuentas puras, para poder probarlas.
nonisolated struct SalidaDeTarjeta {
    let escala: CGFloat
    /// En las coordenadas del detalle.
    let recorte: CGRect
    let transformacion: CGAffineTransform

    init(tarjeta: CGRect, pantalla: CGRect, bajoLaBarra: CGFloat) {
        let escala = pantalla.width > 0 && tarjeta.width > 0 ? tarjeta.width / pantalla.width : 1
        let recorte = CGRect(x: 0, y: bajoLaBarra, width: pantalla.width, height: tarjeta.height / escala)
        // Una transformación gira y escala alrededor del centro: lo que falta para llevar la esquina a su sitio.
        let centro = CGPoint(x: pantalla.width / 2, y: pantalla.height / 2)
        let x = tarjeta.minX - pantalla.minX - centro.x + escala * (centro.x - recorte.minX)
        let y = tarjeta.minY - pantalla.minY - centro.y + escala * (centro.y - recorte.minY)
        self.escala = escala
        self.recorte = recorte
        transformacion = CGAffineTransform(translationX: x, y: y).scaledBy(x: escala, y: escala)
    }
}

/// El sitio de la tarjeta en UIKit, que es lo que la transición necesita para salir de ella y volver.
struct TarjetaQueSeAbre: UIViewRepresentable {
    let radio: CGFloat
    let referencia: Referencia

    @MainActor final class Referencia { weak var vista: Vista? }

    final class Vista: UIView {
        var pila: UINavigationController? {
            var respondedor: UIResponder? = self
            while let actual = respondedor {
                if let controlador = actual as? UIViewController { return controlador.navigationController }
                respondedor = actual.next
            }
            return nil
        }
        var enPilaPlegada: Bool { pila?.splitViewController?.isCollapsed ?? true }

        /// La tarjeta tal como se ve, sacada de su lista y no de la ventana: así no arrastra la barra de pestañas si pasa
        /// por debajo.
        func foto() -> UIView? {
            var arriba = superview
            while let vista = arriba, !(vista is UIScrollView) { arriba = vista.superview }
            guard let arriba else { return nil }
            let copia = arriba.resizableSnapshotView(
                from: convert(bounds, to: arriba), afterScreenUpdates: false, withCapInsets: .zero)
            copia?.layer.cornerRadius = layer.cornerRadius
            copia?.layer.cornerCurve = .continuous
            copia?.clipsToBounds = true
            return copia
        }
    }

    func makeUIView(context: Context) -> Vista {
        let vista = Vista()
        vista.isUserInteractionEnabled = false
        vista.layer.cornerRadius = radio
        vista.layer.cornerCurve = .continuous
        referencia.vista = vista
        return vista
    }

    func updateUIView(_ vista: Vista, context: Context) { referencia.vista = vista }
}

private struct SeExpandeAlAbrirse: ViewModifier {
    let radio: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var referencia = TarjetaQueSeAbre.Referencia()

    func body(content: Content) -> some View {
        content
            .background { TarjetaQueSeAbre(radio: radio, referencia: referencia) }
            .simultaneousGesture(TapGesture().onEnded {
                guard Movimiento.activo(reduceMotion: reduceMotion), let vista = referencia.vista else { return }
                AperturaDePresupuesto.preparar(desde: vista)
            })
    }
}

extension View {
    /// La tarjeta que empuja su detalle lo abre expandiéndose, y vuelve a ella.
    func seExpandeAlAbrirse(radio: CGFloat) -> some View {
        modifier(SeExpandeAlAbrirse(radio: radio))
    }
}
