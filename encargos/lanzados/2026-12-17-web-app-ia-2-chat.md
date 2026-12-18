Yala
# Yala web IA: pantalla de chat conectada a chat.explore con sugerencias y cuota (7/9)
---
toca: webapp/src/worker/ia.ts, webapp/src/worker/app.ts, webapp/src/client/app/api.ts, webapp/src/client/app/ChatIA.tsx, webapp/src/client/app/chat-ia.css, webapp/src/client/app/Shell.tsx, webapp/src/client/app/navegacion.ts, webapp/src/client/app/pantallas.ts, webapp/src/client/i18n/areas/ia.ts, webapp/src/client/i18n.ts, webapp/test/ia/chat.test.ts, tickets/backlog/2026-12-17-web-app-ia-2-chat.md, tickets/done/2026-12-17-web-app-ia-2-chat.md
depende: Yala/web-app-ia-1-puerta-gateway
cierre: cierra-sola
esfuerzo: medium
card: YAL-579
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:40 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 7 de 9 — Chat de Yala IA en la web oficial (autorizado por Jürgen en `t2458u`). Card YAL-579 (https://linear.app/yala-pe/issue/YAL-579). Depende de la parte 6 (`web-app-ia-1-puerta-gateway`). Unas 2 h.

## Contexto
- Con la puerta `WebAIGateway` lista en la parte 6, el Worker web ya puede invocar `chat.explore` (que en modo nube consulta las tablas del usuario con herramientas desde el gateway) y `chat.suggestions`.
- En esta parte 7 construimos la pantalla/panel de chat de Yala IA dentro de la app web.

## Qué se pide
1. **Rutas Worker (`webapp/src/worker/ia.ts`, `app.ts`):**
   - `POST /api/ia/chat`: recibe los mensajes de la conversación, idioma y zona horaria del navegador, valida tamaño/forma y llama a `chat.explore` vía `GATEWAY_WEB_AI`.
   - `POST /api/ia/sugerencias`: devuelve preguntas rápidas sugeridas vía `chat.suggestions` (con fallback local seguro si falla o si no aplica).
2. **Cliente API y UI (`api.ts`, `ChatIA.tsx`, `chat-ia.css`, `Shell.tsx`, `navegacion.ts`, `pantallas.ts`, `i18n/areas/ia.ts`, `i18n.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX antes de diseñar la pantalla/panel de chat de Yala IA (mensajes, chips de sugerencias, estado pensando, tarjetas de error/cuota y barra de entrada).
   - Agrega el acceso a Yala IA en la navegación (`Shell.tsx`, `navegacion.ts`, `pantallas.ts`).
   - Implementa `ChatIA.tsx`: conversación con historial en memoria de sesión, botón de nueva conversación, chips de preguntas sugeridas, estado de carga accesible, render limpio de texto/listas/cifras y estados claros cuando la cuenta es Free (403) o alcanzó su límite diario (429).
   - Registra el área `ia` en `webapp/src/client/i18n.ts` y `webapp/src/client/i18n/areas/ia.ts`.
3. **Pruebas (`webapp/test/ia/chat.test.ts`):**
   - Rutas `/api/ia/chat` y `/api/ia/sugerencias` con stubs locales, manejo de 403 Pro y 429 cuota, y validación de entrada vacía/excedida.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- La web muestra la pantalla de Yala IA, permite enviar preguntas a `chat.explore`, mostrar sugerencias y manejar límites de plan/cuota sin romper la navegación.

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
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-579`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Dónde viven las rutas:** en `webapp/src/worker/ia.ts`, como dos líneas de `RUTAS_DE_IA` (lo que pide la puerta de la parte 6). `app.ts` no necesita cambios: el despachador ya está.
2. **Contexto del chat:** la web no tiene el JSON grande del iPhone. Va un prompt de sistema con las reglas del asistente del iPhone que no dependen de ese JSON y un JSON corto (divisa principal, hoy, zona). Los datos los lee `chat.explore` con sus herramientas. Riesgo anotado: con el interruptor del gateway en 0, `chat.explore` sale sin herramientas y contestará «no tengo ese dato».
3. **Historial:** en memoria de la pestaña (estado del módulo), viajan los últimos 12 turnos; nada se guarda en el Worker.
4. **Validación:** 1 a 60 mensajes, cada texto 1–2000 caracteres tras recortar, el último de la persona; cuerpo máximo 32 KB (413 si pasa).
5. **Sugerencias:** `chat.suggestions` con las categorías de gasto de la persona (`listar_categorias`). Sin categorías, con fallo o sin cupo → `origen: "local"` y la página pone 4 preguntas traducidas. Solo el 403 de plan se devuelve tal cual, para enseñar el aviso de Pro sin gastar una pregunta. Se piden una vez por pestaña.
6. **Estados:** 403 → tarjeta «Yala IA es parte de Pro» (sin botón de compra en la web: se activa en el iPhone); 429 día → «límite de hoy, vuelve mañana»; 429 ráfaga → «espera un minuto»; 503 → «no disponible, reintenta» con botón de reintentar.
7. **Navegación:** sección nueva `ia` (`/ia`), solo nube completa; sustituye el «Yala IA · pronto» de la barra lateral y de «Más».
8. **i18n:** área nueva `i18n/areas/ia.ts` con los 16 idiomas. `i18n.ts` NO se toca: desde el 16-dic las áreas se registran solas (`deArea`) y la prueba de idiomas recorre la carpeta.
9. **Render:** texto con párrafos, listas (`-`, `1.`) y **negritas**, armado como elementos de React (sin HTML crudo).
10. **Prueba de la puerta:** `test/ia/puerta.test.ts` fija que `RUTAS_DE_IA` está vacío; se cambia esa línea a las dos rutas nuevas (fuera del `toca`, consecuencia directa).
11. **Diseño:** referencias de Mobbin — Mailchimp Analytics AI (estado vacío con saludo + chips) y Pi (burbujas y barra de entrada con aviso).
