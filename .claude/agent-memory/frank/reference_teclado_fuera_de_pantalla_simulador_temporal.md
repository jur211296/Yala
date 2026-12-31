---
name: teclado-fuera-de-pantalla-simulador-temporal
description: Si un XCUITest cae con «el teclado existe pero está fuera de la pantalla (y=891)» y HardwareKeyboardLastSeen ya está en 0, se confirma en un simulador temporal, sin borrar el compartido
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: Teclado en y=891, simulador temporal
---

El 31-dic-2026 (Mini, iOS 27.2), `Metas24UITests/test_metaAtada_loQueEntraLaLlena` cayó 2 de 2 con «el teclado existe pero
está fuera de la pantalla (y=891)». Poner `HardwareKeyboardLastSeen` a 0 con el simulador recién arrancado no bastó, y la
preferencia seguía en 0 tras el fallo. En un simulador recién creado con el mismo build pasó a la primera.

**Cómo aplicarlo:** `simctl create "<ticket>-temporal" "iPhone 17 Pro" <runtime>`, correr ahí solo la prueba que cae, y
`simctl delete` al acabar. Separa entorno de código en ~3 min y no toca el simulador que usan las demás sesiones.
`pruebas-rapidas.sh … --sim <udid>` reusa el build. Va con [[reference-teclear-en-una-hoja-con-xcodebuildmcp]].
