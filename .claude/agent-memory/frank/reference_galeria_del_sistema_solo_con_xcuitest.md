---
name: reference-galeria-del-sistema-solo-con-xcuitest
description: La galería de PhotosPicker se conduce con XCUITest por coordenadas, o con axe touch corto (--delay 0.15, 30-nov); axe tap no. Y simctl recordVideo puede quedarse «ocupado»: graba con record_sim_video.
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Galería del sistema: solo XCUITest"
---

Medido el 2026-11-20 (logo propio de pagos planificados, iPhone 17 Pro, iOS 27.2, en la Mini).

- **La galería de `PhotosPicker` corre en otro proceso**: sus fotos no salen en `snapshot_ui` ni en el árbol de la app
  que ve XCUITest (un predicado por `label BEGINSWITH 'foto'` casó con otra imagen y no eligió nada).
- **`axe tap` no elige foto** y un `axe touch --down/--up` largo la deja en la vista previa (pulsación larga) sin salida.
  **Corrección del 2026-11-30 (Mini, iOS 27.2):** `axe touch -x … -y … --down --up --delay 0.15` sí la elige, dos de dos,
  y también abre «Usar una foto» cuando el `tap` de XcodeBuildMCP no la abrió. Las coordenadas son puntos (402 × 874):
  la captura de `screenshot` sale a 368 de ancho, multiplica por 1,0925. Ojo: si la galería aún no está, ese toque cae
  en el selector de debajo («Automático») y lo cierra.
  Device MCP no sirve si está espejando el iPad de Jürgen (la versión Free espeja uno).
- **XCUITest sí**: `app.coordinate(withNormalizedOffset: CGVector(dx: 0.17, dy: 0.42)).tap()` cae en una foto con el
  aviso de «Acceso privado» arriba y sin él; reintentar hasta ver el efecto en la app. Molde:
  `YalaUITests/Flows/PagoLogoPropioUITests.pickAPhoto`. Una foto propia entra con `xcrun simctl addmedia <udid> f.jpg`
  (se pone la primera); `magick` en la Mini no rasteriza SVG (falta `gs`): `qlmanage -t` sí, y `magick` recorta el PNG.
- **`simctl io recordVideo` matado con SIGTERM deja el simulador en «A recording is already in progress»** y la grabación
  siguiente no arranca. `record_sim_video` de XcodeBuildMCP (start/stop con `outputFile`) graba igual; con el XCUITest en
  `test-without-building` el vídeo sale sin el tramo de compilación.

Relacionado: [[reference-video-de-un-xcuitest-en-verde]].
