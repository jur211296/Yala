---
name: un-xcuitest-rojo-deja-preferencias-en-la-unitaria
description: Un XCUITest que cae a medias deja sus preferencias guardadas en el simulador y la siguiente corrida unitaria, que lee UserDefaults.standard, sale con rojos que no son del código
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Un XCUITest rojo ensucia la unitaria siguiente"
---

Medido el 2026-12-30 (YAL-882): `PanelAmountsVisibilityUITests` cayó con el ojo de «Ocultar montos» cerrado, y la batería unitaria de después
dio 5 rojos en tres suites que comparan un importe («S/ •••••» en vez de «S/ 89.90»). Con el ojo abierto, las mismas suites pasaron.

**Why:** la unitaria corre dentro de la misma app instalada, y lo que lee `UserDefaults.standard` ve lo que dejó la prueba de interfaz.

**How to apply:** tras un XCUITest rojo que toque una preferencia, repite la prueba hasta verde o borra la app del simulador antes de la
unitaria. Si aparecen rojos en suites que nadie tocó, mira primero qué dejó la corrida anterior.
