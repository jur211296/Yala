---
name: chips-de-estadisticas-por-ref-y-captura-por-simctl
description: 3-dic-2026 — axe tap --label/coordenada no cambió de pestaña ni de chip en Estadísticas; el tap por ref de snapshot_ui sí. La captura de XcodeBuildMCP devolvió una imagen vieja
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Chips de Estadísticas: ref y simctl"
---

El 2026-12-03, al sacar el «después» de Estadísticas (iPhone 17 Pro, iOS 27.2), pasaron dos cosas:

- **Los toques de axe no llegaron.** Ni `axe tap --label "Tendencias"` ni el toque por coordenada sobre la pestaña
  «Estadísticas» cambiaron nada. Las tres capturas que saqué salieron de Resumen, y el árbol de `axe describe-ui` no lo
  delataba: las seis páginas están montadas y sus etiquetas salen siempre.
- **El toque por ref de `snapshot_ui` sí llegó.** XcodeBuildMCP `tap elementRef` cambió la pestaña y los chips a la
  primera. El `snapshot_ui` que devuelve el propio toque dice qué página quedó (`stats_tab_trends`,
  `stats_tab_records`…).
- **La captura de XcodeBuildMCP salió vieja.** Su `screenshot` devolvió el Panel dos veces con Estadísticas ya en
  pantalla. `xcrun simctl io <udid> screenshot` dio lo real.

**Why:** una tanda de capturas con el chip equivocado parece buena hasta que se miran. Aquí lo pillé por mirar una.

**How to apply:** en Estadísticas, cambia de chip con el ref de `snapshot_ui`. Comprueba la página en el id del scroll
(`stats_tab_*`), no en las etiquetas. Captura con `simctl io`. Es lo contrario de
[[el-tap-de-xcodebuildmcp-se-pierde-en-pantallas-vivas]]: ninguno de los dos caminos vale siempre, así que verifica
cada toque.
