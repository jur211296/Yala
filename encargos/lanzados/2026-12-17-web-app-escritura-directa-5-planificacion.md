Yala
# Yala web: crear, editar y borrar presupuestos, metas de ahorro y pagos planificados directo en la nube (5/9)
---
toca: webapp/src/worker/rutasEscritura.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Presupuestos.tsx, webapp/src/client/app/PresupuestoDetalle.tsx, webapp/src/client/app/Metas.tsx, webapp/src/client/app/Pagos.tsx, webapp/src/client/app/PagoDetalle.tsx, webapp/src/client/i18n/areas/presupuestos.ts, webapp/src/client/i18n/areas/metas.ts, webapp/src/client/i18n/areas/pagos.ts, webapp/test/escritura-personal/planificacion.test.ts, tickets/backlog/2026-12-17-web-app-escritura-directa-5-planificacion.md, tickets/done/2026-12-17-web-app-escritura-directa-5-planificacion.md
depende: Yala/web-app-escritura-directa-4-cuentas-y-catalogos
cierre: cierra-sola
esfuerzo: medium
card: YAL-577
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:40 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 5 de 9 — cierre de los bloques de escritura directa en Yala web (autorizados por Jürgen en `t2456u` y `t2457u`). Card YAL-577 (https://linear.app/yala-pe/issue/YAL-577). Depende de la parte 4 (`web-app-escritura-directa-4-cuentas-y-catalogos`). Unas 2 h.

## Contexto
- Con cuentas, catálogos, movimientos y bandeja ya editables directo en la nube, faltan los tres módulos de planificación personal: Presupuestos, Metas de ahorro y Pagos planificados.
- Recuerda que en `capability_manifest.json` v18, `budgets` tiene el grupo de coherencia `budget` (`limit_amount`, `currency_code`, `natures`, `subcategory_ids`, `account_ids`, `tag_refs`) y `scheduled_payments` tiene el grupo `split`; el Worker debe empaquetarlos siempre como unidad completa.

## Qué se pide
1. **Rutas Worker (`webapp/src/worker/rutasEscritura.ts`):**
   - `POST /api/presupuestos/guardar` y `POST /api/presupuestos/borrar` (grupo de coherencia `budget`)
   - `POST /api/metas/guardar` y `POST /api/metas/borrar`
   - `POST /api/pagos/guardar` y `POST /api/pagos/borrar` (grupo de coherencia `split` cuando aplique)
2. **Cliente API y UI (`api.ts`, `Presupuestos.tsx`, `PresupuestoDetalle.tsx`, `Metas.tsx`, `Pagos.tsx`, `PagoDetalle.tsx`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX antes de diseñar los formularios de presupuestos, metas de ahorro y pagos planificados (reutiliza las hojas y estilos base de `Hoja` / `app.css` para mantener consistencia visual).
   - En Presupuestos: crear, editar y borrar presupuestos (nombre, límite, moneda, periodo, cuentas, subcategorías, etiquetas, naturalezas).
   - En Metas: crear, editar objetivo/fecha/color, actualizar avance y borrar metas de ahorro.
   - En Pagos planificados: crear, editar y borrar pagos recurrentes o únicos (nombre, monto, moneda, recurrencia, fecha, cuenta, subcategoría).
   - Actualiza textos en `i18n/areas/presupuestos.ts`, `metas.ts` y `pagos.ts`.
3. **Pruebas (`webapp/test/escritura-personal/planificacion.test.ts`):**
   - CRUD completo de presupuestos (verificando grupo `budget`), metas y pagos planificados (verificando grupo `split` y borrado tombstone).

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Presupuestos, Metas y Pagos permiten crear, editar y borrar directo en Supabase sin depender del iPhone.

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
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-577`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Dónde vive el código del Worker.** Un fichero nuevo `webapp/src/worker/escrituraPlanificacion.ts` (molde de la parte 4, `escrituraCatalogos.ts`) y una línea por ruta en `rutasEscritura.ts`. Fuera del `toca:`, pero es lo que pide el propio comentario de `rutasEscritura.ts`.
2. **Lectura de lo editable.** `/api/planificacion/editable?tipo=presupuesto|meta|pago&id=` (una línea en `rutas.ts`, como `/api/cuentas/editable` de la parte 4): los formularios necesitan ids y días crudos.
3. **Grupo `budget`.** Si cambia cualquiera de sus 6 columnas viaja entero, con lo que ya tenía la fila en las que no cambian. Al crear, sin filtros (listas vacías), activo, sin alertas, contando compartidos; `limit_rule` no se escribe (nace «fijo» = NULL, como la app).
4. **Grupo `split`.** Cambiar el monto manda `amount` + las 4 columnas de reparto con su valor actual (null en un pago personal). Pagos de Grupos, préstamos y ventas en cuotas → `no_permitido` (sus cuotas las calcula la app).
5. **Calendario del pago.** Una vez, o cada N días/semanas/meses/años desde una fecha; día del mes / día de semana / mes-día del año salen de la fecha (como el editor de la app), así el primer vencimiento es la fecha misma. Fechas a medianoche de la zona de la persona.
6. **Metas: «actualizar avance».** `POST /api/metas/guardar` con `mover: {tipo: agregar|retirar, cuenta, monto}` añade un movimiento a `movements_raw` como `MetasServicio.mover` (céntimos con signo, divisa de la cuenta, claves ordenadas, cuenta en mayúsculas, fecha en segundos). Tope igual que la app: lo sin asignar de la cuenta / lo que la meta tiene ahí, leído con `lecturas/metas.ts`. Un `movements_raw` ilegible no se reescribe.
7. **Metas: divisa.** La de la primera cuenta al crear; no cambia después. El apartado inicial de la app (`initial_allocations_raw`) no se ofrece: se aparta con «Agregar» tras crear.
8. **Borrar** = las funciones `web_delete_*` (tombstone), con segundo toque en la UI.
9. **UI.** Hojas con `Hoja` + `formulario.tsx` (referencias Mobbin: Bonsai «Set Budget», Expensify, Contra). Listas de cuentas/subcategorías/etiquetas de `/api/registros/filtros`.
