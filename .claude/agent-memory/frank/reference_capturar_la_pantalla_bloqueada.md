---
name: capturar-la-pantalla-bloqueada
description: Cómo fotografiar y medir una Live Activity en la pantalla bloqueada del simulador sin Simulator.app ni Device MCP — axe button lock, describe-ui da el alto, y qué estropea después las unitarias
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Capturar y medir la pantalla bloqueada"
---

En la Max no hay Simulator.app (Xcode sin `Applications/`) y Device MCP Free suele estar reflejando el iPhone 14, así
que su `press_button lock` no llega al simulador. Lo que funcionó el 2026-12-13 (identidad de la tarjeta, YAL-421):

- **Bloquear:** `axe button lock --udid <UDID>`; **desbloquear:** `axe button home` dos veces.
- **Abrir la tarjeta:** `simctl launch … -uitest -uitest-skip-onboarding -uitest-seed minimal -uitest-live-demo <estado>`,
  9 s, bloquear, 3 s, `simctl io screenshot`. La demo cierra las tarjetas anteriores; `-uitest-live-applepay tarjeta`
  NO cierra las de demo (quedó una de voz encima).
- **Permisos:** la primera tarjeta pide «¿Permitir actividades…?» y la segunda «¿Quieres seguir permitiendo…?» encima de
  la tarjeta: `axe tap --label "Permitir"` y luego `--label "Permitir siempre"`. Un `simctl erase` los vuelve a pedir.
- **Medir el alto:** `axe describe-ui` da la tarjeta como un `Button` de ~363 pt de ancho con y > 250; su `height` es
  el alto (cuadró con los píxeles). Los botones de DENTRO de la tarjeta no salen con etiqueta: se tocan por coordenada.
- La pantalla bloqueada pinta la tarjeta en su variante oscura aunque el aparato esté en claro.

**Después de esto, las unitarias no arrancaron** dos veces seguidas («The test runner hung before establishing
connection», 0 casos, 6-7 min perdidos cada una), con el simulador reiniciado y asentado. `simctl erase` lo curó a la
primera. ⇒ tras conducir la pantalla bloqueada, borra el simulador antes de correr pruebas. Relacionado:
[[ax-loaded-timeout-se-cura-reiniciando]], [[unitarias-no-en-el-se]].
