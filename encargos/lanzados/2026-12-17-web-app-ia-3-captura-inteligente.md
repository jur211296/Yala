Yala
# Yala web IA: captura inteligente por texto, foto de boleta y voz con guardado directo (8/9)
---
toca: webapp/src/worker/ia.ts, webapp/src/worker/app.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/apuntar/CapturaIA.tsx, webapp/src/client/app/apuntar/apuntar.css, webapp/src/client/i18n/areas/apuntar.ts, webapp/src/client/i18n/areas/ia.ts, webapp/test/ia/captura.test.ts, tickets/backlog/2026-12-17-web-app-ia-3-captura-inteligente.md, tickets/done/2026-12-17-web-app-ia-3-captura-inteligente.md
depende: Yala/web-app-ia-2-chat
cierre: cierra-sola
esfuerzo: medium
card: YAL-580
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:40 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 8 de 9 — Captura inteligente con IA en la web oficial (autorizado por Jürgen en `t2458u`). Card YAL-580 (https://linear.app/yala-pe/issue/YAL-580). Depende de la parte 7 (`web-app-ia-2-chat`). Unas 2 h.

## Contexto
- En iOS el usuario puede registrar gastos rápidos dictando por voz, subiendo una foto/boleta o pegando texto libre (`voice.transcribe`, `photo.read`, `text.parse`).
- Ahora que la web ya tiene escritura directa en `tx_items` (parte 2) y la puerta `WebAIGateway` (parte 6), podemos ofrecer la misma captura inteligente en el navegador y guardar los movimientos resultantes directo en la nube.

## Qué se pide
1. **Rutas Worker (`webapp/src/worker/ia.ts`, `app.ts`):**
   - `POST /api/ia/captura/texto`: recibe texto libre, adjunta el catálogo de cuentas/subcategorías/etiquetas del usuario y llama a `text.parse`.
   - `POST /api/ia/captura/foto`: recibe imagen (validando MIME y tope de tamaño) y llama a `photo.read`.
   - `POST /api/ia/captura/voz`: recibe audio (`multipart/form-data`), transcribe con `voice.transcribe` y parsea con `text.parse` respetando `notePairing` (1 sola cuota por nota de voz).
   - Devuelve una lista normalizada de borradores/propuestas editables (monto, moneda, fecha, descripción, cuenta sugerida, subcategoría sugerida, tipo).
2. **Cliente API y UI (`api.ts`, `Apuntar.tsx`, `apuntar/CapturaIA.tsx`, `apuntar/apuntar.css`, `i18n/areas/apuntar.ts`, `i18n/areas/ia.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX antes de diseñar el flujo de captura por texto, foto/boleta y audio + tarjeta de revisión previa al guardado.
   - Integra `CapturaIA.tsx` en `Apuntar.tsx` con 3 modos claros: texto libre, foto/boleta (selector de archivo + redimensionado seguro en navegador antes de subir) y voz (grabación con `MediaRecorder` cuando el navegador lo soporta o subida de archivo de audio).
   - Muestra las propuestas detectadas (1 o varias) editables y permite guardarlas directo en la nube usando `crearMovimiento` (`POST /api/movimientos/crear`), con estados claros de 403 Pro y 429 cuota.
3. **Pruebas (`webapp/test/ia/captura.test.ts`):**
   - Validación de texto, foto y voz (incluyendo límites de tamaño/MIME, flujo `voice.transcribe` → `text.parse` y normalización de múltiples movimientos) usando stubs locales.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Desde «Apuntar» en la web se puede capturar por texto, foto/boleta o voz, revisar los movimientos detectados y guardarlos directo en Supabase.

## Qué NO hay que tocar
- `gateway/`, `shared-core/`, `webapp/supabase/`, `Yala/`, `YalaTests/`, `qa/`.
- Sin llamadas reales pagas a proveedores de IA ni despliegues.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-580`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Dónde vive el código del Worker.** En `ia.ts`, como pide la puerta de la parte 6 (una línea por ruta en `RUTAS_DE_IA`). `app.ts` no necesita cambios: el despacho y los errores ya están.
2. **Formato de la voz.** `multipart/form-data` (campo `audio` + `idioma` y `zona`), como pide el encargo. Se añade a `leerCuerpoDeIA` sin quitar el audio crudo que ya prueba la parte 6.
3. **Formato de la foto.** JSON con `data:image/…;base64`, reducida en el navegador a 1536 px (el `maxEdge` de `photo.read`) y JPEG. Tope 4 MB decodificados; se aceptan JPEG, PNG y WebP y se comprueban los bytes de cabecera.
4. **Prompts.** Port de los del iPhone (`TranscriptionParserService.buildSystemPrompt` y `ImageVisionService.systemPrompt`), más corto, con la lista de cuentas al final (regla «Modo nube»: la web es siempre la nube). El esquema lo impone la fila del gateway.
5. **De nombres a ids.** El Worker mapea por nombre plegado contra el catálogo visible; un nombre que no existe se descarta. La cuenta de la IA solo vale si una palabra de su nombre está escrita en el medio de pago o en la frase (`CuentaSolaAlLeer.cuentaDeIA`). En la foto, la subcategoría sale de una tabla corta tipo de comercio → palabras del nombre (solo tipos sin duda).
6. **notePairing.** Automático: transcribir y leer usan el mismo cubo de la cuenta; no se manda nada extra.
7. **Etiquetas.** Viajan los nombres; las que casan se guardan con `crearMovimiento` (el Worker ya acepta `etiquetas`). Se añade `etiquetas?` a `DatosRegistro`.
8. **UI.** Referencias de Mobbin: Alta, Structured, Lifesum. En la hoja «Nuevo registro» (no al editar) una fila «Apuntar con IA» con Escribir · Foto o boleta · Voz; la captura reemplaza el formulario hasta volver con «Apuntar a mano». Tarjetas editables con «Guardar» y «Guardar todos».
9. **Errores.** 403 plan/prueba, 429 día/ráfaga, 413 grande, 400 formato, resto no disponible, con textos propios de la captura (los del chat dicen «preguntas»).
10. **Textos.** Nuevos en `i18n/areas/ia.ts` (`tCaptura`), en los 16 idiomas.
