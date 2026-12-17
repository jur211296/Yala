---
name: el-tap-de-xcodebuildmcp-se-pierde-en-pantallas-vivas
description: Toques sintéticos que dicen SUCCEEDED y no llegan (XcodeBuildMCP en pantalla viva; axe tap también en quieta): touch 0,1 s o --tap-style physical
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "El tap de XcodeBuildMCP se pierde en pantallas vivas"
---

El `tap` de XcodeBuildMCP (y `axe tap`, que el 2026-10-04 estaba roto en esta Mac; el 2026-10-15 ya funcionaba: ver [[conducir-simulador-con-axe]]) **no dispara el botón
mientras la vista se repinta sin parar** — la hoja de voz grabando actualiza tiempo y nivel cada 0,1 s. El resultado
dice `SUCCEEDED` con las coordenadas correctas y el temporizador sigue corriendo. `touch` con `down: true, up: true,
delay: 0.1` sobre el mismo `elementRef` entra a la primera.

**Why:** el 2026-10-04 lo confundí dos veces con un bug de la app (Listo «no respondía» en la hoja vieja y en la nueva)
antes de probar un toque con duración. La hoja estaba bien.

**How to apply:** si un botón «no responde» en el simulador en una pantalla viva, repite con `touch` 0,1 s antes de
abrir hipótesis sobre el código. XCUITest no tiene el problema (su `tap()` ya dura). Ver [[instrumentar-gana-a-razonar]].

**Corroborado el 2026-10-04 (registro por imagen), y más ancho de lo que decía:** también se perdió sobre una hoja
QUIETA recién presentada (la de elegir fuente, sin nada animándose): `tap` → SUCCEEDED y la ráfaga de capturas
enseñó la hoja intacta 14 fotogramas. `touch` 0,1 s funcionó a la primera las cinco veces. ⇒ en capturas de QA,
`touch` por defecto, no como reintento.

**Y con `axe tap` en pantalla QUIETA, medido el 2026-12-02 (chips de Estadísticas y «+» flotante, iOS 27.2).** Con la
app al 0 % de CPU, `axe tap --id …` decía «completed successfully» en el punto exacto y el chip no cambiaba: con la build
BASE, 1 ronda de 3 sin cambiar en 5 toques; con la nueva, 2 de 3. Parecía una regresión de la variante B y no lo era.
`axe tap --tap-style physical` (pulsar y soltar): 3 de 3 al primer toque. ⇒ en guiones de capturas, `--tap-style
physical` siempre, y comprueba el efecto en el árbol (`axe describe-ui`) antes de la foto; el control de la build base
con el mismo guion es lo que separa un fallo del conductor de uno de la app.

**Corroborado el 2026-12-03 (lote A de «Solo gastos», asistente de Nueva cuenta):** justo tras lanzar Yala y dentro de
las hojas, `tap` de XcodeBuildMCP y `axe tap` se perdían a ratos. Entró siempre con `tap` + `preDelay: 0.5` +
`postDelay: 1.5` sobre el `elementRef` de un `snapshot_ui` recién hecho (la referencia caduca: `SNAPSHOT_EXPIRED`).

**14-dic-2026 (Bandeja → transferencia):** con axe, un toque en «Guardar» lanzado mientras la hoja aún se animaba
no llegó, y lo tomé por un bug («Guardar no hace nada»). Al repetirlo salió la pantalla de éxito, y el log ya mostraba
la cadena «Transferencia guardada». Antes de dar algo por roto al conducir a mano: repite el toque con la pantalla
quieta y lee el log de la app.
