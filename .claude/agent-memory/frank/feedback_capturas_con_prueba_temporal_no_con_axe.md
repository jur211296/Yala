---
name: capturas-con-prueba-temporal-no-con-axe
description: Para capturas de evidencia de varias pantallas (antes/después, claro/oscuro/AX5), una prueba XCUITest temporal con TEST_RUNNER_YALA_CAPTURE_* rinde más que conducir con axe; se borra antes del gate
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: Capturas con prueba temporal, no con axe
---

En la pieza 4 de la mascota (15-dic-2026) intenté conducir el simulador con axe y XcodeBuildMCP para sacar las capturas. No funcionó bien:

- los toques por id se perdían durante animaciones y hojas;
- `setup_deck_current` no abría con axe;
- `axe type` dejó el teclado en modo físico y hubo que borrar el simulador.

Lo que funcionó fue una clase XCUITest temporal en `YalaUITests/<X>CapturasTMP/`. Recibe variables por `TEST_RUNNER_YALA_CAPTURE_DIR/PREFIX/DARK/AX`, que llegan al runner sin el prefijo. La corro con `pruebas-rapidas.sh probar -only-testing:…`. Para el «antes», la misma build con `-mascotaVisible NO`.

**Why:** cada pasada (7 pantallas en un modo) tardaba unos 4-5 min y repetirla no costaba nada. Con axe me pasé más de media hora sin un juego completo.

**How to apply:** si hacen falta capturas de más de dos pantallas, escribir la prueba temporal desde el principio. Hay que moverla fuera del árbol antes del `/gate`, porque no se commitea. Y no dar por buena una captura sin mirarla: la de Atajos se quedó en la página anterior en las tres pasadas.
