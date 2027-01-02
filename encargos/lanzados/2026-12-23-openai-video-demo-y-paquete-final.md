Yala
# OpenAI: grabar video demo de 90 s con cuenta demo y generar ZIP final del plugin
---
card: YAL-739
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
toca: mcp/openai-plugin/plugin.json, mcp/openai-plugin/README.md, Web/public/demo/yala-chatgpt-demo.mp4, docs/propuestas/postulacion-tienda-chatgpt/index.html, tickets/done/openai-video-demo-y-paquete-final.md
---

Escrito: 2026-12-23. Jürgen decidió ese día (t2563u): «Una sesión con cuenta demo y súbanlo directamente». Sigue a YAL-627 (paquete y material de postulación) y a `Yala/openai-token-dominio` (PR #1686 y #1687, ya mergeados).

## Contexto

Dan dejó el borrador `1.0.0 · Draft` del plugin de Yala en https://platform.openai.com/plugins sin enviarlo a revisión. Estado del borrador según Dan (23-dic):
- Dominio verificado con Challenge Base URL `https://yala-app.pe`.
- Conector MCP autorizado con «Reviewer sign-in» usando la cuenta demo (correo retirado: el repo es público; está en el archivo de secretos); 8 herramientas descubiertas, sin hallazgos.
- Skills `budget-check`, `monthly-spending` y `recurring-review`: «Checks passed».
- Único pendiente bloqueante: «Incomplete review information», por el video demo vacío.

En `origin/2.4`, `mcp/openai-plugin/plugin.json` ya no menciona «free» (PR #1686) y `review.demo_recording_url` está vacío a propósito, para que el validador frene hasta que exista el video.

## Qué hay que hacer

1. **Leer el guion completo** en `docs/propuestas/postulacion-tienda-chatgpt/` (`plantilla.html`, sección «Video de 90 segundos»; `index.html` lo muestra). Son 8 escenas, de 0:00 a 1:30:
   - 0:00–0:08 Yala en el iPhone: Panel con datos de ejemplo y la nube activada. «Yala keeps your personal finances on iPhone.»
   - 0:08–0:22 ChatGPT web → conectar el plugin Yala → pantalla de permiso de Yala → «Continue» → inicio de sesión con la cuenta demo → de vuelta en ChatGPT. «Connect Yala to ChatGPT with your Yala account.»
   - 0:22–0:36 «How much have I spent this month, and on what?»: se ve la llamada a `resumen_periodo` y la respuesta con categorías y comercios. «Ask about your spending in plain words.»
   - 0:36–0:46 «How am I doing with my budgets?»: `estado_presupuestos` marca uno excedido y uno en riesgo. «See which budgets need attention.»
   - 0:46–0:56 «What do I pay every month in subscriptions?»: `listar_recurrentes` con totales y pagos a revisar. «Review your recurring payments.»
   - 0:56–1:12 «Jot down 25 soles for lunch today, paid in cash»: `apuntar_movimiento`, ChatGPT dice que es un borrador; corte al iPhone con el borrador en la Bandeja y su confirmación. «Drafts wait in your Inbox until you confirm them.»
   - 1:12–1:22 «Transfer 200 soles to Ana»: ChatGPT explica que Yala no mueve dinero; ninguna herramienta. «Yala never moves money or edits your records.»
   - 1:22–1:30 Yala → Ajustes → «Tu IA» → desconectar; cierre con la URL de privacidad. «Disconnect anytime. yala-app.pe/privacy»
   Si cabe sin pasar de 90 s, puedes sumar una toma corta de saldos («What are my account balances right now?», `listar_cuentas`), que es uno de los casos de prueba; no es obligatorio.
2. **Grabar el video real** con la cuenta demo del revisor. Las credenciales están en `~/Secrets/yala-mcp-production/cuenta-revisor-chatgpt.json` (`{"email", "password", "user_id"}`). Ojo: el 23-dic esa carpeta existe en la **Mini** (`/Users/max-jur/...` no; ahí `~/Secrets/` no tiene `yala-mcp-production/`). Si no está en tu máquina, busca una vía sancionada para leerla sin copiarla al repo (por ejemplo, el mismo archivo en la otra máquina de Jürgen) y, si no la hay, dilo. **Nunca** escribas la contraseña en el repo, en commits, en el PR, en logs, en capturas ni en el resumen de cierre; tampoco debe verse en ningún fotograma del video.
   - Grabación de pantalla real de ChatGPT web interactuando con el conector `https://mcp.yala-app.pe/mcp`, sin voz, con subtítulos en inglés claros y legibles (los del guion), duración ≤ 90 s.
   - Las tomas del iPhone (Panel, Bandeja, Ajustes → «Tu IA») con datos de ejemplo de la cuenta demo en el simulador.
   - Herramientas disponibles en la Max: Google Chrome, Safari, `screencapture`, `ffmpeg`. Puedes grabar con el navegador local si tiene sesión o con Playwright/Chrome controlado.
   - Si ChatGPT web no tiene sesión, pide un login humano (Google/Apple/correo con código) o cualquier paso que no puedas completar solo, **no inventes ni montes una grabación falsa**: documenta exactamente qué bloqueó, en qué paso y qué haría falta, y deja el resto del trabajo hecho hasta donde se pueda.
   - Revisa visualmente los fotogramas clave de cada escena (extrae cuadros con `ffmpeg` y míralos) para confirmar que se ve la interacción real, que los subtítulos se leen y que no aparece ninguna credencial ni dato personal real.
3. **Alojar el video** en una URL pública HTTPS directa y estable: `Web/public/demo/yala-chatgpt-demo.mp4`, comprimido H.264 (idealmente < 15 MB). La web ya sirve MP4 estáticos así (p. ej. `https://yala-app.pe/guias/apple-pay-es-light.mp4` responde 200 con `video/mp4`). La web de producción se publica desde `1.0`: abre un PR chico contra `1.0` con solo el video y llévalo también a `2.4` en tu PR contra `2.4`. Alternativa aceptable: un enlace no listado de YouTube o Vimeo, solo si puedes subirlo sin credenciales nuevas y queda público o no listado.
4. **Actualizar `mcp/openai-plugin/plugin.json`**: poner la URL verificada en `review.demo_recording_url` (en `2.4`). Si `docs/propuestas/postulacion-tienda-chatgpt/generar.py` regenera `index.html`, córrelo en el mismo PR. Actualiza `mcp/openai-plugin/README.md` si dice que el video falta.
5. **Verificar la URL pública** cuando el PR de `1.0` esté mergeado y publicado: `curl -sI <url>` debe dar 200 y `content-type: video/mp4` (o la página del video si es YouTube/Vimeo). Esta espera de publicación es parte de tu trabajo; no esperes el CI de otros PR ajenos.
6. **Regenerar el ZIP final** con los ficheros en la raíz:
   ```bash
   cd mcp/openai-plugin && zip -r /Users/max-jur/yala-openai-plugin-final.zip plugin.json mcp.json skills assets
   ```
   Hazlo desde el contenido ya actualizado de `2.4` (o de tu rama si el PR aún no entró, y dilo). Comprueba el contenido con `unzip -l`. Si la máquina donde corres no es la Max, deja además una copia en `/Users/max-jur/yala-openai-plugin-final.zip` de la Max y di dónde quedó. El ZIP queda listo para que Dan lo suba al borrador y lo envíe a revisión en OpenAI, sin esperar otro OK de Jürgen. Tú no entras al portal de OpenAI ni envías nada.
7. Nota del trabajo en `tickets/done/openai-video-demo-y-paquete-final.md`: URL del video, duración, tamaño, resultado de la verificación y ruta del ZIP. Si hubo bloqueo, el detalle exacto.

## Qué NO hay que tocar

- La contraseña ni el `user_id` de la cuenta demo fuera de su archivo de secretos.
- `mcp/src/`, el código Swift de la app, los iconos originales y `mcp/openai-plugin/assets/`.
- Los textos de la ficha, salvo que el validador exija algo; no reintroducir precios, «free» ni promociones.
- `mcp/plugin/` y el material de la postulación a Claude.
- El portal de OpenAI: no subir el ZIP ni enviar a revisión desde esta sesión.
- Datos reales de Jürgen ni su iPhone personal.

## Cómo se sabe que está bien

- El MP4 existe, dura 90 s o menos, no tiene voz, lleva subtítulos en inglés legibles y muestra la interacción real con el conector de Yala siguiendo el guion.
- La URL pública responde 200 con `video/mp4` (o es un enlace no listado verificado).
- `mcp/openai-plugin/plugin.json` es JSON válido, lleva esa URL en `review.demo_recording_url` y sigue sin menciones de precios.
- `/Users/max-jur/yala-openai-plugin-final.zip` existe, tiene `plugin.json`, `mcp.json`, `skills/` y `assets/` en la raíz y ninguna credencial.
- Si algo impidió grabar, queda documentado exactamente qué bloqueó, sin grabación inventada.
- PR contra `2.4` y PR chico contra `1.0`, abiertos y en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`; el video para producción va además en un PR chico contra `1.0`.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de otro PR ajeno. Si al abrir tu PR choca con la base, rebasa una sola vez y resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues el conector ni subas nada a TestFlight.

## Cierre

Termina con `/cerrar-total`. En «Necesita de ti» deja la URL del video y la ruta del ZIP final para que Dan lo suba y envíe a revisión. Lo que de verdad impida seguir va con `BLOQUEANTE:`.

## Paso 0 — decisiones

> Resueltas en modo nocturno: las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Se puede grabar el video completo esta noche?** → No. Se preserva el trabajo y se pide decisión.
Por qué, medido el 23-dic en la Mini: (1) `chatgpt.com` abre sin sesión en el Chrome conectado; (2) la escena de
conexión pide teclear la contraseña del revisor en `mcp.yala-app.pe`, que es producción, y la sesión no escribe
contraseñas ahí; (3) la app solo entra con Apple o Google (`CloudAuthService.swift`), así que la cuenta demo, de correo
y contraseña, no se puede abrir en el iPhone. Alternativa descartada: simular ChatGPT o los borradores; el encargo lo
prohíbe.

**D2 · ¿Qué se adelanta?** → Las tomas de la app que no dependen de la cuenta y el montaje con subtítulos, probado.
Por qué: así, con las tomas de ChatGPT, el video sale con un comando. Alternativa descartada: parar sin dejar nada.

**D3 · ¿La toma de «Tu IA» cuenta como real?** → Es la pantalla real con un conector de prueba de la versión de
desarrollo. Se graba, se dice, y usarla en el video lo decide Jürgen.
Por qué: presentarla a OpenAI como la desconexión de la cuenta demo sería falso.

**D4 · ¿Se rellena la URL y se arma el ZIP final?** → No. `review.demo_recording_url` sigue vacío y no se crea
`yala-openai-plugin-final.zip`.
Por qué: un ZIP llamado «final» sin video acabaría subido al portal. Tampoco hay PR contra `1.0`: no hay video.
