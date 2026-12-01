//
//  DividirBoletaKeyboard.swift
//  Yala
//
//  Tocar fuera del campo cierra el teclado en una `List` (QA guiado de la 2.3 build 13, 30-nov-2026: en «Dividir una
//  boleta» no lo hacía en ningún campo). Las pantallas con `ScrollView` usan `dismissKeyboardOnTap()` de siempre; en una
//  `List` ese `onTapGesture` se come los toques de las filas (regla de `swiftui-ds.md`, medido en «Vincular un
//  navegador»), y una capa de fondo no recibe nada porque la lista se queda con todo el toque.
//
//  Aquí va un reconocedor de UIKit que no cancela toques (las filas, los selectores y los botones siguen recibiendo el
//  suyo), convive con todos los gestos y no recibe los toques que caen dentro de un campo de texto: tocar otro campo
//  mueve el foco en vez de bajar el teclado.
//

import SwiftUI
import UIKit

extension View {
    /// En una `List` con campos de texto: tocar fuera de un campo baja el teclado sin quitarle el toque a nadie.
    func dividirBoletaDismissesKeyboardOnOutsideTap() -> some View {
        // Un reconocedor de UIKit se cuelga con `.gesture`; su delegado lo hace simultáneo con todo.
        gesture(DividirBoletaOutsideTapGesture())
    }
}

struct DividirBoletaOutsideTapGesture: UIGestureRecognizerRepresentable {

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UITapGestureRecognizer {
        let tap = UITapGestureRecognizer()
        tap.cancelsTouchesInView = false
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        tap.delegate = context.coordinator
        return tap
    }

    func handleUIGestureRecognizerAction(_ recognizer: UITapGestureRecognizer, context: Context) {
        guard recognizer.state == .ended else { return }
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// Un toque dentro de un campo de texto (o de una de sus piezas internas) no es «fuera».
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var view = touch.view
            while let current = view {
                if current is UITextField || current is UITextView { return false }
                view = current.superview
            }
            return true
        }

        /// Convive con todo: el toque de la fila o del botón ocurre igual.
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}
