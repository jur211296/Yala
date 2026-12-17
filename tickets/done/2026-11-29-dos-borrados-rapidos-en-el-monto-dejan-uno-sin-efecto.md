---
id: 2026-11-29-dos-borrados-rapidos-en-el-monto-dejan-uno-sin-efecto
status: done
priority: medium
area: "nuevo-registro, monto"
created: 2026-11-29
updated: 2026-12-16
source: "punto 1 de «Robustez de avisos y correo» (29-nov-2026); viene del PR del pulido 2.3 (cursor del monto en miles)"
---

# Dos ⌫ seguidos en el monto de Nuevo registro dejan uno sin efecto

## Qué ve la persona

Con «1,049,500» escrito en el monto, dos toques rápidos de ⌫ deberían dejar «10,495». A veces queda «104,950»: uno de
los dos borrados no hizo nada.

## Medido (29-nov-2026, Mini, iPhone 17 Pro, iOS 27.2, Yala Dev)

- La prueba de interfaz de abajo, con los dos ⌫ en un solo `typeText` (más rápido que un dedo): **1 de 3 corridas en
  rojo**, en la primera ráfaga tras arrancar la app: `XCTAssertEqual failed: ("104,950") is not equal to ("10,495")`.
- Las otras dos corridas (5 rondas, 2 ráfagas por ronda) y un diagnóstico de 15 ráfagas seguidas: todo verde. El fallo
  es de tiempo, no de lógica.

## Dónde está (leído del código; el mecanismo exacto es inferido)

- El campo es un `TextField` con el teclado del sistema (`NewTransactionView.swift`, el `HStack` del monto). El
  reformateo de miles va en su `onChange(of: viewModel.amountString)` → `reformatAmountKeepingCaret(_:)`, que filtra el
  texto, calcula el cursor con `AmountInputHelper.caretOffset(afterReformatting:caretOffset:into:)` a partir de
  `amountSelection` y escribe texto y selección de vuelta.
- `NewTransactionViewModel.deleteLastDigit()` es del teclado numérico propio: ese campo no lo usa. El encargo de
  robustez partía de ahí y no casaba.
- Inferido, sin instrumentar: con dos ⌫ en la misma ráfaga, el segundo llega mientras SwiftUI aún no aplicó el texto y
  el cursor del primer reformateo. `amountSelection` puede ir un toque por detrás del texto, el cursor se recoloca
  donde no toca y el segundo ⌫ borra la coma de miles, que el filtro vuelve a poner: el borrado no se ve. El PR del
  pulido lo describió igual («uno cayó tras la coma»).

## Corrección propuesta

1. En `reformatAmountKeepingCaret`, calcular el cursor con el **cambio entre el valor anterior y el nuevo** (el
   `oldValue` del `onChange`: prefijo y sufijo comunes), no leyendo `amountSelection`, que en una ráfaga puede ser de
   otro texto. Función pura en `AmountInputHelper` (o `Logic/`), con sus unitarias: teclear, borrar, en medio, decimales
   y la ráfaga.
2. Si lo único que cambió es que desapareció un separador de miles, tratarlo como borrar el dígito de delante de ese
   separador (lo que hace cualquier campo de importes con miles).
3. Las dos cosas solo tocan esa función y el `onChange` (cierre de una línea, por el compilador de Xcode 26.6 del CI).
   Nada visual.

**Por qué no se hizo en el lote de robustez:** `NewTransactionView.swift` estaba en «Qué NO hay que tocar» y otra
sesión de Yala lo estaba cambiando a la vez (textos grandes en Nuevo registro). Frank lo encola después de esa sesión.

## La prueba que lo reproduce

Va en `YalaUITests/` (scheme Yala Dev). Sale roja ~1 de 3 corridas sin el arreglo; con él tiene que salir verde 5 de 5.

```swift
//
//  RobustezAvisosYCorreoUITests.swift
//  YalaUITests
//
//  Robustez de avisos y correo (29-nov-2026). Punto 1: dos ⌫ en la MISMA ráfaga (un solo `typeText`, más rápido que un
//  dedo) borran dos dígitos del monto de Nuevo registro. El PR del cursor en miles lo dejó fuera: con un ⌫ por llamada
//  pasaba, y con los dos juntos uno se quedaba sin efecto 1 de 2 corridas.
//
//  Scheme Yala Dev. Corre sola: `-only-testing:YalaUITests/RobustezAvisosYCorreoUITests`.
//

import XCTest

final class RobustezAvisosYCorreoUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func openNewRecord(_ app: XCUIApplication) -> XCUIElement {
        let new = app.buttons["panel_action_new"]
        XCTAssertTrue(new.waitForExistence(timeout: 15), "Sin el botón de nuevo registro en el Panel.")
        new.tap()
        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10), "No se abrió Nuevo registro.")
        return amount
    }

    private func amountText(_ field: XCUIElement) -> String {
        (field.value as? String) ?? ""
    }

    /// Dos ⌫ en una sola llamada, cinco veces seguidas sobre montos con coma de miles: cada ráfaga quita dos dígitos del
    /// final. Cinco rondas porque el fallo salía 1 de 2: con una sola el caso podría pasar por suerte.
    func test_dosBorradosEnRafaga_quitanDosDigitos() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let amount = openNewRecord(app)
        amount.tap()
        let rafaga = XCUIKeyboardKey.delete.rawValue + XCUIKeyboardKey.delete.rawValue
        let rondas: [(teclea: String, queda: String)] = [
            ("1049500", "10,495"),
            ("88", "1,049,588"),  // vuelve a 7 dígitos para la ronda siguiente
        ]
        for vuelta in 1...5 {
            amount.typeText(rafaga + rafaga + rafaga + rafaga + rafaga)  // vacía lo que hubiera (hasta 10 dígitos)
            for digit in rondas[0].teclea { amount.typeText(String(digit)) }
            XCTAssertEqual(amountText(amount), "1,049,500", "Vuelta \(vuelta): el monto no salió como se tecleó.")
            amount.typeText(rafaga)
            XCTAssertEqual(amountText(amount), rondas[0].queda, "Vuelta \(vuelta): la ráfaga de dos ⌫ no quitó dos dígitos.")
            amount.typeText(rondas[1].teclea)
            XCTAssertEqual(amountText(amount), "1,049,588", "Vuelta \(vuelta): tras la ráfaga, lo tecleado no cae al final.")
            amount.typeText(rafaga)
            XCTAssertEqual(amountText(amount), "10,495", "Vuelta \(vuelta): la segunda ráfaga no quitó dos dígitos.")
        }
    }
}
```

## Resolución (2026-12-16, lote `2026-12-16-bugs-teclas-del-monto-y-ipad`)

La causa inferida arriba no era el cursor atrasado: UIKit ejecutaba el segundo ⌫ dentro del reformateo y lo pisaba. El arreglo
vacía esa cola antes de reformatear (`AmountLiveField`, en `AmountInputHelper.swift`). Con la app trabada, de 3 de 10 bien a
10 de 10. La prueba de arriba vive en `YalaUITests/BugsMontoEiPad/`; la carrera, en `YalaTests/BugsMontoEiPad/`. El punto 2 de la
propuesta no se hizo: con teclado físico se confunde con suprimir hacia delante.
