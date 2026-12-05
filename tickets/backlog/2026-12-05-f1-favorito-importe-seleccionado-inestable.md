---
id: 2026-12-05-f1-favorito-importe-seleccionado-inestable
status: backlog
priority: medium
area: pruebas de interfaz, Nuevo registro, favoritos
created: 2026-12-05
updated: 2026-12-05
source: gate del lote pulido-2-3-1-hallazgos (hallazgo fuera de su alcance)
---
# F1 de favoritos falla una de cada tres o cuatro veces, también en 2.3.1 sin tocar

## Qué se midió (4 y 5-dic, Mini, iPhone 17 Pro con iOS 27.2, `Yala Dev`, solo en el simulador)

`FavoritesAlRegistrar23UITests.test_f1_tappingAFavorite_opensTheKeyboardWithTheAmountSelected`, línea 79:

> XCTAssertEqual failed: ("Optional("12.00")") is not equal to ("Optional("4.5")") - Escribir sustituye el importe del
> favorito en vez de sumarse a «12.00».

El campo se queda en «12.00»: lo tecleado no llega al importe, ni sumado ni en sustitución.

| Árbol | Verdes | Rojos |
|---|---|---|
| `origin/2.3.1` (17e5f0c375), con los ficheros de Nuevo registro del lote devueltos a la base | 9 | 3 |
| Árbol del lote pulido-2-3-1-hallazgos | 14 | 6 |
| El lote con el favorito guardado en un objeto que el formulario no lee (sin repintar el formulario al tocar) | 4 | 2 |
| El lote sin el rasgo `.isSelected` del favorito | 6 | 2 |

Con `-test-iterations` (4, 6 y 8) y el simulador solo. La tasa es parecida en los cuatro (≈25-33 %). El rojo ya estaba
en la base, y ni repintar el formulario ni el rasgo de accesibilidad lo explican.

## Hipótesis (inferida, sin medir)

La selección del importe se pide con un `Task` que espera `FavoriteAmountSelection.focusDelay` (50 ms), da el foco y
luego selecciona. El test escribe en cuanto el teclado existe y el campo deja de moverse. Si `typeText` llega antes de que
el campo tenga el foco de verdad, XCUITest puede teclear en otro sitio o perder las teclas. Para comprobarlo: mirar el
vídeo del `.xcresult` de un rojo y ver dónde está el cursor al teclear.

## Qué decidir

- Si en un iPhone real también se pierde lo escrito justo después de tocar un favorito, es un bug de producto: la
  selección tiene que estar puesta antes de aceptar teclas.
- Si solo le pasa a XCUITest, el test espera a que el importe tenga el foco (`value` seleccionado o `hasKeyboardFocus`)
  antes de `typeText`. Mientras tanto, a la cuarentena si vuelve a salir en la nocturna.

## Cómo reproducir

```bash
bash qa/scripts/sim-lock.sh -- xcodebuild -scheme "Yala Dev" -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test \
  -only-testing:YalaUITests/FavoritesAlRegistrar23UITests/test_f1_tappingAFavorite_opensTheKeyboardWithTheAmountSelected \
  -test-iterations 8
```
