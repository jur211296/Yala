---
name: capturar-la-pantalla-bloqueada
description: Cómo fotografiar una Live Activity en la pantalla bloqueada y en la isla del simulador sin Simulator.app — lock con duración, la isla solo sale en vídeo, otra app delante en vez de home, y borrar antes de las pruebas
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

**Actualizado el 2026-12-15 (Yala IA en las Live Activities, YAL-454), Mini con Xcode 27.2:**
- **Bloquear:** `axe button lock --duration 0.3`; sin duración no bloquea.
- **La isla dinámica NO sale en `simctl io screenshot`**: graba 3 s con `simctl io recordVideo --codec h264` y saca el
  último cuadro con `ffmpeg -sseof -0.5 -frames:v 1`. La grabación falla a veces sin aviso (fichero viejo o vacío):
  bórralo antes y reintenta hasta 3 veces.
- **`axe button home` deja de responder** a ratos (tras un `erase` interrumpido, y luego dentro de la app): para ver la
  isla, pon otra app delante (`simctl launch … com.apple.Preferences`) y abre la expandida con una pulsación larga en
  (201, 20) con `axe touch --down/--up`. Para desbloquear: `home --duration 0.3` (despierta) y un deslizamiento hecho
  con `axe touch --down` encadenados de y=860 a y=300; `axe swipe` no desbloquea.
- En la pantalla bloqueada los toques van con `axe touch --down/--up`; `axe tap` por coordenada no llega.
- **Mira la isla expandida ENTERA, no un recorte**: un corte de los botones por abajo se escapó en el primer artifact
  porque el recorte lo tapaba (ya pasaba sin la mascota).

**2026-12-15, Max (Xcode 27.3, iOS 27.2), al revés que en la Mini:** `axe button lock` **sin** duración bloquea; con 0,3
no hizo nada y con 1 s abrió Siri. Comprueba siempre el bloqueo con `axe describe-ui | grep "para desbloquear"` y repite
hasta que salga. `axe button home` una o dos veces desbloqueó.

**2026-12-21 (cuenta regresiva, YAL-650), Max:** recién bloqueada, la pantalla queda atenuada y un contador
(`Text(timerInterval:countsDown: true)`) sale «4:--»; ni un toque la despertó. **Para ver la tarjeta despierta, con
segundos: otra app delante (`simctl launch … com.apple.Preferences`) y bajar el Centro de notificaciones con
`axe swipe --start-x 80 --start-y 5 --end-x 80 --end-y 600`**; ahí sale la tarjeta igual que en la bloqueada. Y en
zsh, `set -- $p` no parte la cadena: un bucle de capturas con eso escribió todo a rutas vacías sin avisar.
