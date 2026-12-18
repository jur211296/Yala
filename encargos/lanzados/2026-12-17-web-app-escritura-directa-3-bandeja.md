Yala
# Yala web: aprobar borradores directo a movimientos reales, editar y descartar en Bandeja (3/9)
---
toca: webapp/src/worker/rutasEscritura.ts, webapp/src/worker/lecturas/bandeja.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/client/app/bandeja.css, webapp/src/client/i18n/areas/bandeja.ts, webapp/test/escritura-personal/bandeja-escritura.test.ts, tickets/backlog/2026-12-17-web-app-escritura-directa-3-bandeja.md, tickets/done/2026-12-17-web-app-escritura-directa-3-bandeja.md
depende: Yala/web-app-escritura-directa-2-movimientos
cierre: cierra-sola
esfuerzo: medium
card: YAL-575
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:40 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 3 de 9 de la escritura directa en Yala web (autorizada por Jürgen en `t2456u` y `t2457u`). Card YAL-575 (https://linear.app/yala-pe/issue/YAL-575). Depende de la parte 2 (`web-app-escritura-directa-2-movimientos`). Unas 2 h.

## Contexto
- Hoy la Bandeja web muestra los borradores pendientes sincronizados en `inbox_drafts` (de correo del banco, Apple Pay, voz, imagen, etc.), pero no permite aprobarlos a movimientos reales ni editar/descartar borradores que vinieron fuera de la web.
- Con las RPCs `web_approve_inbox_draft`, `web_update_inbox_draft` y `web_discard_inbox_draft` de la parte 1, la web puede aprobar borradores directo a `tx_items` en una sola transacción y sincronizar el resultado al iPhone.

## Qué se pide
1. **Rutas Worker (`webapp/src/worker/rutasEscritura.ts`, `lecturas/bandeja.ts`):**
   - `POST /api/bandeja/aprobar`: recibe el id del borrador y los ajustes finales (cuenta, subcategoría, monto, fecha, nota, etiquetas), arma el grupo `money` del movimiento y llama a `web_approve_inbox_draft` (crea el `tx_item` y marca el borrador aprobado atómicamente).
   - `POST /api/bandeja/editar`: actualiza los campos editables de cualquier borrador pendiente en `inbox_drafts` vía `web_update_inbox_draft`.
   - `POST /api/bandeja/descartar`: descarta el borrador vía `web_discard_inbox_draft`.
2. **Cliente API y UI (`api.ts`, `Bandeja.tsx`, `BandejaDetalle.tsx`, `bandeja.css`, `i18n/areas/bandeja.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX para revisión y aprobación rápida de elementos en bandeja.
   - En `BandejaDetalle.tsx` y `Bandeja.tsx`: permite editar cuenta, categoría/subcategoría, monto, fecha y nota del borrador; aprobar directo como movimiento real (desaparece de pendientes y refresca contadores/saldos); y descartar con confirmación.
   - Retira cualquier copy que indique que solo se puede aprobar desde el iPhone.
3. **Pruebas (`webapp/test/escritura-personal/bandeja-escritura.test.ts`):**
   - Aprobar borrador (validando creación de movimiento + transición de estado), editar borrador, descartar borrador y manejo de borrador ya procesado / 409 cuenta congelada.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Desde la Bandeja web se puede revisar, editar, aprobar directo a Registros o descartar cualquier borrador sin abrir el iPhone.

## Qué NO hay que tocar
- `webapp/supabase/`, `gateway/`, `shared-core/`, `Yala/`, `YalaTests/`, `qa/`.
- Nada de deploy ni SQL contra Supabase/Cloudflare.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-575`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Dónde viven los manejadores.** Fichero nuevo `webapp/src/worker/escrituraBandeja.ts` (molde de `escrituraMovimientos.ts`), registrado con tres líneas en `rutasEscritura.ts`; `lecturas/bandeja.ts` gana solo la lectura de un borrador por id. Fuera del `toca`, pero nuevo: no puede chocar con nadie.
2. **Aprobar como el iPhone (`DraftService.approveDraftCore`).** Exige cuenta, importe y subcategoría; la divisa es la de la cuenta; la fecha no puede ser futura (por día); si el día no cambia se conserva el instante del borrador (`date ?? created_at`); nota y etiquetas del borrador si la página no manda otras. Un borrador de grupo → 403; una subcategoría de transferencia → 400 (el iPhone crea el par y pide la otra cuenta: queda en el iPhone). El grupo `money` con la tasa del día, con `grupoMoney` de la parte 2.
3. **Fuera, a propósito:** la memoria de comercios y el pago programado que marca el iPhone al aprobar (la base rechaza los de pago programado con 403), los gastos de grupo y las transferencias.
4. **Editar** manda solo lo que cambia, con las copias para pintar (`cached_*`) y `needs_user_input` sin lo ya completado.
5. **Refrescar saldos tras aprobar** necesita una línea en `Shell.tsx` (pasar `trasEscribir` y las cuentas a la Bandeja). Fuera del `toca`; menor y reversible → se hace y se anota.
6. **Copy «se aprueba en tu iPhone»:** la nota de cabecera vive en los 16 ficheros de idioma generales; en vez de tocarlos, la Bandeja deja de pintarla y pinta una nota nueva del área `bandeja`. `soloLectura` queda solo para lo que la web no puede aprobar (grupo, transferencia).
7. **UI** (referencia Mobbin: detalle lateral de Revolut, campos en sitio de Bonsai, acciones al pie de Subframe): el detalle de un pendiente pasa a formulario (tipo, monto, cuenta, categoría con el selector de «Nuevo registro», fecha, nota) con «Aprobar» principal, «Guardar cambios» si hay cambios y «Descartar» con segundo toque, sin diálogos del navegador.
