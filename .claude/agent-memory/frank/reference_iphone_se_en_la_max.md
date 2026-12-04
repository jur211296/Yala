---
name: iphone-se-en-la-max
description: En la Max hay un iPhone SE (3rd generation) en iOS 27.2 creado el 29-nov-2026 para medir texto grande; se usa por UDID
metadata:
  type: reference
  indice: entorno
  titulo: "iPhone SE en la Max"
---

`iPhone SE (3rd generation)`, UDID `E8BFD9E9-EFE9-486E-A8AE-00A30CF75412`, runtime `iOS-27-2` (el mismo del 17 Pro).
Creado el 29-nov-2026 para el saludo de Primeros pasos a AX5. Funciona con `test-without-building` sobre los productos del
17 Pro (mismo `-derivedDataPath`). Va siempre por `id=`, y de uno en uno con el 17 Pro (apaga el otro antes).
`OfertaProMazoCentradoUITests/test_final_conDerecho_ofertaEnLaTarjeta` cae en el SE («El botón cabe sin bajar») y pasa en el
17 Pro: es del tamaño de pantalla, no de un cambio. Antes de fiarte, `xcrun simctl list devices | grep E8BFD9E9`.
