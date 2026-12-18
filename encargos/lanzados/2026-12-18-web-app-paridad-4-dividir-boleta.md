Yala
# Yala web paridad: dividir boleta ítem por ítem (manual y con foto o voz IA) hacia Grupos o Personas (4/9)
---
toca: webapp/src/worker/ia.ts, webapp/src/worker/groupsWrite.ts, webapp/src/worker/app.ts, webapp/src/client/app/api.ts, webapp/src/client/app/DividirBoleta.tsx, webapp/src/client/app/dividir-boleta.css, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/Personas.tsx, webapp/src/client/i18n/areas/grupos.ts, webapp/test/paridad/dividir-boleta.test.ts, tickets/backlog/2026-12-17-web-app-paridad-4-dividir-boleta.md, tickets/done/2026-12-17-web-app-paridad-4-dividir-boleta.md
depende: Yala/web-app-paridad-3-favoritos
cierre: cierra-sola
esfuerzo: medium
card: YAL-585
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:52 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 4 de 9 de paridad de Yala web con iOS (autorizada por Jürgen en `t2460u`). Card YAL-585 (https://linear.app/yala-pe/issue/YAL-585). Depende de `Yala/web-app-paridad-3-favoritos`. Unas 2 h.

## Contexto
- En `gateway/src/ai/tasks.ts` ya existen las tareas de recibos: `receipt.photo`, `receipt.transcribe` y `receipt.voice` (y `WebAIGateway` ya las expone desde la parte 6 de IA).
- En la web ya existe `groupsWrite.ts` para registrar gastos en Grupos y escritura directa personal. Falta el flujo completo de «Dividir boleta» ítem por ítem (manual o con foto/voz IA) y enviarlo directo a un grupo o a personas.

## Qué se pide
1. **Rutas Worker (`webapp/src/worker/ia.ts`, `groupsWrite.ts`, `app.ts`):**
   - `POST /api/ia/boleta/foto`: envía la imagen a `receipt.photo` vía `GATEWAY_WEB_AI` y devuelve líneas de ítems, propina/impuesto y total.
   - `POST /api/ia/boleta/voz`: transcribe (`receipt.transcribe`) y asigna quién consumió qué (`receipt.voice`) respetando `notePairing`.
   - Soporte en `groupsWrite.ts` para registrar el gasto dividido con cuotas exactas por participante (no solo reparto igual) cuando la suma cuadra con el total.
2. **UI (`DividirBoleta.tsx`, `dividir-boleta.css`, `Grupos.tsx`, `Personas.tsx`, `api.ts`, `i18n/areas/grupos.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX para división de recibos ítem por ítem (asignar personas a cada ítem, repartir propina/impuesto proporcionalmente y revisar cuánto le toca a cada quien).
   - Acceso desde `Grupos.tsx` y `Personas.tsx`: modo manual o subiendo foto de boleta / dictando quién comió qué, edición de ítems/propina y envío directo al grupo o registro personal correspondiente.
3. **Pruebas (`webapp/test/paridad/dividir-boleta.test.ts`):**
   - Cálculo exacto de cuotas por ítem + propina/impuesto (sin pérdida de céntimos), rutas `receipt.photo`/`receipt.voice` con stubs y validación de suma.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Dividir una boleta (manual o por foto/voz) asigna montos exactos y guarda directo en Grupos o Personas.

## Qué NO hay que tocar
- `gateway/`, `webapp/supabase/`, `Yala/`, `YalaTests/`, `qa/`.
- Sin llamadas reales pagas a APIs de IA ni despliegues.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-585`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass, nocturno)

1. **Cuotas exactas sin tocar el gateway.** La entrada `WebGroupsWriter` solo escribe reparto igual y `gateway/` está fuera. Mandar cuotas que el gateway ignoraría guardaría un reparto igual equivocado. Decido: `/api/grupos/gasto-exacto` valida que las cuotas sumen el total al céntimo y lo escribe como el MENOR número de gastos de reparto igual que da a cada persona su cuota exacta (personas con la misma cuota juntas si `equalSplit` lo permite; con todas iguales, un solo gasto). Ids derivados del de la página: reenviar no duplica. Queda card para el soporte nativo `split_type: exact` en el gateway.
2. **Qué guarda desde Personas.** En la app, «Dividir una boleta» solo registra TU parte (borrador en la Bandeja) y no crea deudas a personas sin grupo. La web hace lo mismo con `/api/borradores` (la web no escribe préstamos).
3. **Algoritmo.** Port en céntimos enteros de `ReceiptSplitLogic.shares` (céntimo que rota, mayor resto para la propina proporcional, descuentos, sin negativos). Vive en `groupsWrite.ts` y lo usa la página.
4. **Quién es quién.** La IA devuelve nombres; los casa la página (como `ReceiptPeopleMatcher`). La lista de personas no viaja.
5. **Rutas de IA con alcance `viva`** (una cuenta solo Grupos también divide boletas) y sin leer catálogo; la divisa principal llega de la página para la regla del «$».
6. **Extras.** En Grupos nacen sin incluir; desde Personas entran los que la frase menciona (paridad con `includesSaidExtras`). Los atajos «Propina 10 %»/«Servicio 10 %» nacen sin incluir (Jürgen 2026-11-05: nunca un reparto por defecto).
7. **Textos.** Los de la app (16 idiomas) generados de `DividirBoleta.strings` y `receiptSplit.*`; solo 3 propios de la web.
8. **Mobbin.** Sin sesión en Chrome: la referencia es el propio flujo del iPhone (es paridad).
9. **Fuera del `toca:`** dos `export` en `apuntar/CapturaIA.tsx` (reusar la reducción de foto y la zona) en vez de duplicarlas.
