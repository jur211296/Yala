---
name: conducir-el-iphone-real-con-device-mcp
description: Cómo conducir y grabar el iPhone 14 de pruebas desde la Max o la Mini con Device MCP, y qué no hace (teclado, open_url, PasteButton, Google, bloqueo, Atajos).
metadata:
  type: reference
  indice: raiz
  titulo: "Conducir el iPhone real con Device MCP"
---

Medido el 2026-11-05 en la Max (Device MCP 0.5.0 gratis, iPhone 14 iOS 27.2 por cable):

- **Registrado a mitad de sesión no da tools**: se le habla por stdio con un cliente JSON-RPC (`device-mcp` +
  `initialize` + `tools/call`); `start_recording`/`stop_recording` sobreviven entre procesos (el .mov va a
  `~/Movies/Device MCP/`). Requiere el servidor MCP encendido en la app (lo enciende Jürgen).
- **`fill`/`type_text` teclean como teclado inglés**: con el teclado español del iPhone `:/=&` salen cambiados
  (`httpsÑ--yala'app…`). Letras y dígitos sí. Para texto con símbolos: `set_clipboard` y que pegue Jürgen.
- **`open_url` pide aprobación en la Max** y caduca a los 2 min. Sin ella: `xcrun devicectl device process launch
  --payload-url <url> <bundle>` entrega el enlace a la app.
- **El `PasteButton` no responde a toques sintéticos tampoco en el iPhone real**: tiene que tocarlo Jürgen.
- Google (`accounts.google.com`), Face ID, ajustes del sistema: Jürgen. Ver [[device-mcp-lo-enciende-jurgen]],
  [[el-iphone-de-pruebas-es-el-14-por-cable]].
- La Max no tenía cuenta de desarrollador en Xcode: Jürgen la añadió (Xcode › Settings › Accounts); sin ella,
  0 identidades y `No Accounts`.

**En la Mini también (2026-11-10)**: Jürgen instaló Device MCP y el iPhone 14 va por Wi-Fi (`iPhone de JURGEN`). Si no
sale entre las herramientas de la sesión, el binario es `/Applications/Device MCP.app/Contents/MacOS/device-mcp` y se le
habla igual por stdio (initialize → notifications/initialized → tools/call; un proceso por tanda vale, la grabación
sobrevive). Para escribir «con el teclado de la pantalla», `list_elements` con `include_keyboard: true` y `tap` en las
teclas: `press_key` manda teclas de hardware, no lo que hace un dedo. `wait` no admite `device`.

Medido el 2026-11-09 (Device MCP con tools en sesión, versión gratis):

- **`build_and_run` es de la licencia Pro.** Sin ella: `xcodebuild -scheme "Yala Dev" -configuration Debug-Dev
  -destination id=<udid> -allowProvisioningUpdates build` y `xcrun devicectl device install app --device <udid> <.app>`.
- **`save_screenshot` con `overwrite: true` pide aprobación en la Max** y caduca a los 2 min, colgando el batch:
  usa siempre un nombre nuevo.
- **Atajos sirve de Siri sin voz**: Atajos › Yala Dev › la acción lanza el App Intent; vale para el camino de la hoja
  de Pro. La galería de widgets y Atajos enseñan contactos y apps personales: no las captures.
- **StoreKit en Yala Dev instalada así**: «No pudimos cargar los precios». Lo de compras va con TestFlight
  ([[qa-en-yala-dev-antes-que-prod]]).

Medido el 2026-11-14 (barrido de la parte 2, iPhone 14, iOS 27.2.1):

- **Los seams `-uitest-*` van en el iPhone real** con `launch_app` + `arguments` (p. ej. `-uitest -uitest-reset
  -uitest-pro -uitest-voice-result two`): sirve para lo que el teléfono no reproduce sin voz ni red. `-uitest-reset`
  borra la sesión; el siguiente arranque normal pide «reabre Yala» para soltar el iCloud, y luego la bienvenida.
- **Con una animación viva (la onda de la hoja de voz) el árbol de accesibilidad se queda congelado** en la pantalla
  anterior: `list_elements` devuelve otra vista. Para una etiqueta de VoiceOver, verifica en textos y tests.
- **Widget en dos toques:** pulsación larga sobre el icono de Yala Dev → la fila de tamaños de arriba lo convierte en
  widget sin pasar por la galería (que enseña apps personales). Para deshacerlo, pulsación larga → el tamaño icono.
- `press_button home` puede dejarte en otra página de inicio con apps personales: no la captures; desliza a la de Yala.

Medido el 2026-11-14 (barrido, parte 3):

- **`devicectl … process launch --console` dentro de `timeout N` MATA la app al vencer** (signal 15): para capturar
  la consola de un arranque y seguir mirando, deja el plazo largo o reabre la app después; si no, la «pantalla de
  inicio» que ves es tu propio corte, no un cierre de Yala.
- **`scroll_to` de Device MCP se cuelga >120 s** en pantallas largas de Yala (Más, Panel) y el batch pasa a segundo
  plano: usa `scroll` con `distance` y una captura.
- **Para volver a la app tras «Inicio», toca su icono**, no `launch_app`: con la app suspendida `launch_app` la
  relanzó y perdió la pantalla (y el filtro) que estabas probando.

Medido el 2026-11-14 (lote B del barrido):

- **`devicectl … process launch --console` solo trae `print`**: los breadcrumbs con `Logger` (`CloudSyncBreadcrumb`) no
  salen. Para leer un desenlace en el teléfono, que el breadcrumb imprima también en `#if DEBUG` (así se vio
  `CloudSignOut swap COMPLETED`). Engánchala en segundo plano y **no uses `launch_app` después**: relanza y corta la consola.
- Tras eliminar la cuenta en la nube, Google vuelve a pedir el consentimiento («Iniciar sesión en Yala» → «Continuar»
  abajo, con scroll).

Medido el 2026-11-14 (prueba B0 del atajo del banco):

- **El iPhone 14 se bloquea solo a los pocos minutos y tiene código**: desbloquearlo es de Jürgen
  (`request_human_action` + `preguntar-bot`). Deja la prueba «con el iPhone bloqueado» para el final, después de todo lo
  que pida el teléfono desbloqueado; si no, la sesión se queda esperando su mano a mitad.
- **`tap_text` cae por OCR en lo que haya debajo si el diálogo ya se fue**: buscando «OK» de un `Mostrar contenido` tocó
  el icono de Grok Bot (chats personales) en el dock. Para un botón de un diálogo, `tap` por coordenadas tras la captura.
- **Atajos se conduce bien con Device MCP**: buscador de acciones, «Seleccionar variable», renombrar. Para leer qué
  recibe una automatización, añade «Copiar en el portapapeles» y lee con `get_clipboard` (sobrevive al bloqueo).
- **Una acción de Atajos solo DEBUG en Yala Dev** que programa una notificación local con retardo sirve para simular
  avisos de otras apps («Al recibir una notificación de Yala Dev»): el molde es `BankNoticeTestEmitIntent`.

Medido el 2026-11-14 (pagos recurrentes S1):

- **Un toque justo después de abrir una hoja se pierde**: el interruptor de la hoja de ajustes no cambió y parecía un
  bug de la app. Con la hoja ya quieta (una captura antes), el mismo toque funcionó. Tras abrir una hoja, captura o
  `wait_for` antes de tocar dentro, y comprueba el estado después.
- **Para un «antes» y «después» con los mismos datos**: instala la build de la base (git archive), siembra con
  `-uitest -uitest-reset -uitest-skip-onboarding -uitest-seed realista`, prepara el estado, captura, e instala encima la
  build nueva con `devicectl device install app` (conserva los datos) y lanza sin `-uitest-reset`.

Medido el 2026-12-01 (barrido antes de la build 15, Mini, iPhone 14 iOS 27.2.1):

- **`pinch` sí llega a un `MagnifyGesture`** («Ajustar foto» del logo propio): el deslizador se movió con cada pellizco.
  Un gesto de dos dedos ya no es motivo para dejarle una prueba a Jürgen.
- **Los avisos del iPhone de Jürgen (calendario, Grok Bot, Slack) se ponen sobre la franja de arriba y se llevan el
  toque**: dos veces abrió otra app. Antes de tocar por coordenada en los ~130 pt de arriba, una captura; si hay aviso,
  espera o toca por `ref`. Nunca escribir en la app que se abra: volver con `launch_app`.
- **`wait_for` y `tap_text` fallan a menudo con «Text recognition failed»** cuando el texto no está en el árbol:
  `list_elements` con `since:` sirve de espera barata.

Medido el 2026-12-15 (pieza 1 de la mascota, Max, iPhone 14 iOS 27.2.1 por USB):

- **Device MCP gratis refleja UN aparato**: con el simulador reflejado, cualquier llamada al iPhone da «mirrors one device
  at a time». Apaga el simulador (`simctl shutdown`) y `select_device` con el UDID del iPhone: pasa a reflejarlo sin
  que Jürgen toque nada.
- **`devicectl … process launch` necesita `--` antes de los argumentos de la app**: sin él, `-mascota-arnes` se lee
  como banderas cortas de devicectl («Missing value for '-t'»). Y su `--console` trae los `print`, no los `NSLog`; para
  una medida, mejor un texto en pantalla con id y leerlo con `list_elements` (leer el árbol sube la CPU esa lectura).
- **Yala Dev en el iPhone de pruebas puede estar en la bienvenida, sin sesión**: una pantalla de depuración que se
  presenta encima queda tapada. Una que sustituye a la raíz con un argumento de lanzamiento no depende del estado.

Medido el 2026-12-22 (prueba de widgets retirados, Mini, iPhone 14 iOS 27.2.1 por cable):

- **El aparato por defecto de Device MCP puede ser el iPhone 18 PERSONAL de Jürgen** (Wi-Fi, marcado `*` en
  `list_devices`): un `batch_commands` con `then: elements` que falló en `select_device` devolvió igual su pantalla. Corre
  `list_devices` primero, pasa `device` con el UDID en CADA paso y no uses `then` hasta tener seleccionado el 14.
- **Tras reiniciarlo no responde por cable hasta que alguien pone el código** (`not currently reachable`): avisa y espera
  con un `until` sobre `devicectl device info lockState` en segundo plano.
- **Bloquear y mirar sin desbloquear:** `press_button lock` y luego `home` enciende la pantalla bloqueada; la captura sale.
- **Galería de inicio sin ver apps personales:** su buscador («Buscar widgets»). La de bloqueo no tiene buscador.

Medido el 2026-12-23 (unir gastos en la Bandeja, Mini, iPhone 14 iOS 27.2.1 por cable):

- **La versión gratis de Device MCP corta a los 15 min por arranque de la app.** Sin ella se sigue igual:
  `xcrun devicectl device capture screenshot --device <udid> --destination x.png` captura, y un gancho temporal que
  dispara la acción por `NotificationCenter` y escribe los conteos por `--console` hace de dedo.
- **`-uitest-seed` no siembra en Yala Dev si ya hay datos**, y `-uitest-reset` borra su sesión: la pareja de prueba la
  inserta el gancho. Un aviso de prueba lleva el `userInfo` real (`yala.kind` incluido), o la limpieza no lo reconoce.
