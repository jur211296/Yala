---
name: conducir-simulador-con-axe
description: Para recorrer muchas pantallas en el simulador, axe (describe-ui filtrado + tap por id o punto) cuesta una fracción de snapshot_ui; sus trampas medidas el 2026-10-15
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Conducir el simulador con axe"
---

En el barrido de QA del 2026-10-15 recorrí ~40 pantallas con `axe` (CLI en `/opt/homebrew/bin/axe`, v1.8.0) en vez de
`snapshot_ui` de XcodeBuildMCP, que devuelve 3-5 k tokens por pantalla porque arrastra todo lo que hay debajo de una hoja.

- **Leer:** `axe describe-ui --udid <U>` devuelve JSON; un script que imprime `rol|label|id|valor @x,y` filtrado por
  texto da 2-10 líneas. Ojo: también lista lo que queda **detrás** de la hoja, así que filtra por id.
- **Tocar:** `axe tap --id <accessibilityIdentifier> --wait-timeout 5 --udid <U>` resuelve el punto solo. Con ids que
  llevan espacios falló en silencio: toca por punto.
- **Pulsación con duración:** `axe touch -x <x> -y <y> --down --up --delay 0.15` (son `-x/-y`, no `--x`). Hace falta
  para widgets, la pantalla de inicio (pulsación larga de 2 s) y vistas que se repintan.
- **El estilo de toque cambia el resultado (medido el 2026-10-16, axe 1.8.0, iOS 27.0, molde de la ficha):**
  `axe tap` por defecto (simulador) dejó de abrir Yala IA y de desplegar «Tus finanzas»; con `--tap-style physical`,
  sí. Pero en el iPad ese toque físico sobre una tarjeta con menú contextual (cuenta, grupo) se lee como pulsación
  larga y abre el menú: ahí, `--tap-style simulator`. Y un `TextField` solo tomó el foco con `axe touch --down`,
  0,25 s, `--up` (con `tap`, lo tecleado se perdía en silencio). Un toque en los ~3 s tras `uitest_ready` también se
  perdía. Si un toque «no hace nada», prueba los tres antes de culpar a la app. **Los botones de cristal de la barra de
  Registros (iOS 27.2, 2026-11-11) no respondieron a `axe tap` ni por id ni por punto; `axe touch --down --up --delay
  0.15` sí**, y lo mismo las filas y los botones de una alerta: para capturas del «antes», empieza por `touch`.
  **«¿Entre quiénes?» de Dividir una boleta (iOS 27.2, 2026-12-01):** `axe key 40` (Intro) no envía el nombre y el
  siguiente se pega detrás («NeroAna»); el «+» no responde con `axe tap` por defecto ni con el teclado cerrado de forma
  fiable. Lo que funcionó cada vez: `axe type` → toque fuera (200,250) para bajar el teclado → `axe tap -x 360 -y 334
  --tap-style physical`. Y ojo con `$VAR` de flags en zsh: no se parte, pásalos literales.
- **Escribir:** `axe type` no escribe tildes ni «ñ» («No keycode found for character: 'é'»): escribe sin ellas.
- **Ver:** `simctl io <U> screenshot` + `sips -Z 700` a JPEG; las coordenadas de la imagen × (402/ancho) dan puntos.
- **El importe del formulario de gasto de grupo no se deja escribir a mano (medido el 2026-10-21, iOS 27.0):** tras
  teclear la descripción con `axe type`, ni `axe type`, ni `axe tap --id`, ni `type_text` de XcodeBuildMCP metieron «90»
  en `group_expense_amount` (`decimalPad`, `fixedSize`): seguía «0.00» y sin teclado en pantalla. Tres intentos y un
  snapshot de 4 k tokens. ⇒ **un flujo que necesita importe se conduce con un XCUITest** (`typeText` sí escribe) y las
  capturas salen del propio test (`TEST_RUNNER_<VAR>` + `app.screenshot().pngRepresentation.write`), que además queda
  como red. Y erase antes de volver a XCUITest (regla del teclado físico de `testing.md`).
- Las marcas de selección de Fotos se pintan con retraso: el contador «Mostrar selección (N)» es la verdad, no la captura.
- (2026-11-12) En Registros, «Más filtros», los chips de moneda y el segmentado del monto ignoran `axe tap` (por id y por
  punto) y responden a `axe touch -x X -y Y --down --up --delay 0.1`. Dentro de la hoja de Filtros, un `axe swipe` hacia
  ARRIBA desplaza sin cerrarla. Llegar al año pasado en «Todo el tiempo» a golpe de swipe se pasa de largo: para eso,
  XCUITest con el separador de mes.
- (2026-12-27, iOS 27.2) `axe swipe` sin `--delta` en Ajustes se leía como toque y abría filas; con `--delta 4 --duration
  0.6` desplaza. Un interruptor se cambia arrastrándolo ~28 pt a lo ancho, no con `tap`.
- (2026-12-27) **Dejar los avisos «en silencio» en el simulador:** «Cambiar en Configuración» abre Configuración en la raíz
  y ahí no hay fila Notificaciones; se llega por Apps › Yala Dev › Notificaciones, y «Pantalla bloqueada» y «Tiras» se
  apagan con `axe tap` sobre su marca.
- (2026-12-27) **Una cifra pasada con «≈»:** borrar de `ZEXCHANGERATE` las fechas de ese tramo en el store UITest, con la
  app cerrada; sin una cuenta en otra divisa no se marca nada.

**How to apply:** en cualquier `/qa` o `/barrido-qa` largo. Para un toque suelto con elementRef, el MCP sigue valiendo.
Relacionado: [[capturar-el-menu-de-compartir]], [[el-tap-de-xcodebuildmcp-se-pierde-en-pantallas-vivas]].
