Yala
# Yala web paridad: crear, editar y cerrar o adelantar compras en cuotas directo en la nube (6/9)
---
toca: webapp/src/worker/rutasEscritura.ts, webapp/src/worker/lecturas/cuotas.ts, webapp/src/worker/lecturas/cuotasCalculo.ts, webapp/src/client/app/api.ts, webapp/src/client/app/Cuotas.tsx, webapp/src/client/app/cuotas.css, webapp/src/client/i18n/areas/cuotas.ts, webapp/test/paridad/cuotas-escritura.test.ts, tickets/backlog/2026-12-17-web-app-paridad-6-cuotas.md, tickets/done/2026-12-17-web-app-paridad-6-cuotas.md
depende: Yala/web-app-paridad-5-grupos-completo
cierre: cierra-sola
esfuerzo: medium
card: YAL-587
escrito: 2026-12-17
pruebas-ui: no
---

Escrito: 2026-12-17 17:52 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en `origin/2.4` antes de construir.

Parte 6 de 9 de paridad de Yala web con iOS (autorizada por Jürgen en `t2460u`). Card YAL-587 (https://linear.app/yala-pe/issue/YAL-587). Depende de `Yala/web-app-paridad-5-grupos-completo`. Unas 2 h.

## Contexto
- Hoy `webapp/src/client/app/Cuotas.tsx` es solo lectura sobre las columnas de cuotas en `tx_items` (`qa/cloud/cuotas_2_4_columns.sql` y `ventas_cuotas_2_4_columns.sql`).
- Con `web_upsert_tx_item` y `web_delete_tx_item` ya activos desde la parte 1 de escritura directa, podemos crear, editar y cerrar/adelantar compras en cuotas directo en Supabase respetando exactamente las reglas de cálculo de cuotas de iOS.

## Qué se pide
1. **Rutas Worker (`webapp/src/worker/rutasEscritura.ts`, `lecturas/cuotas.ts`, `lecturas/cuotasCalculo.ts`):**
   - `POST /api/cuotas/guardar`: crea o edita un plan de cuotas (monto total/por cuota, número de cuotas, fecha de inicio, cuenta/tarjeta, subcategoría, intereses/sin intereses) generando/actualizando los `tx_items` correspondientes con su grupo `money` y metadatos de cuotas compatibles con iOS.
   - `POST /api/cuotas/cerrar`: cierra o adelanta cuotas restantes de una compra en cuotas (ajustando o marcando las cuotas pendientes igual que en iOS).
2. **UI (`Cuotas.tsx`, `cuotas.css`, `api.ts`, `i18n/areas/cuotas.ts`):**
   - **Mobbin primero:** consulta Mobbin como referencia de diseño UI/UX para alta, edición y adelanto/cierre de compras en cuotas con cronograma claro.
   - Botón «Nueva compra en cuotas», hoja de edición de un plan existente y acción «Adelantar / cerrar cuotas» con vista previa del impacto antes de confirmar.
3. **Pruebas (`webapp/test/paridad/cuotas-escritura.test.ts`):**
   - Alta de plan de cuotas (paridad de montos y fechas), edición y cierre/adelanto.

## Cómo se sabe que está bien
- `npm run typecheck`, `npm test` y `npx vite build` en `webapp/` en verde.
- Desde `Cuotas.tsx` se pueden crear, editar y cerrar/adelantar compras en cuotas directo en Supabase.

## Qué NO hay que tocar
- `gateway/`, `shared-core/`, `webapp/supabase/`, `Yala/`, `YalaTests/`, `qa/`.
- No aplicar SQL ni desplegar.

## Reglas operativas
- **Diseño UI/UX (REGLA DURA):** antes de diseñar o construir pantallas, formularios, modales o flujos nuevos, consulta **Mobbin** (conector mobbin) como referencia de diseño UI/UX y alinéalo con el sistema visual actual de Yala web (`app.css`, tokens y componentes `Hoja`).
- **Nada se publica en producción ni se despliega desde esta sesión.** No corras `wrangler deploy`/`npm run deploy:staging`, no apliques SQL ni migraciones en Supabase ni en Cloudflare, y no toques secretos. Deja todo listo en el repo y anota los pasos de SQL/deploy para Dan en el cuerpo del PR y en el cierre.
- **Sin gasto extra:** nada de llamadas reales a APIs pagas de IA ni créditos fuera del plan de Claude; todas las pruebas usan stubs/mocks locales.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o más robusta y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero o requiera decisión de producto de alto impacto NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de `origin/2.4`, gana este encargo; anota la contradicción en el cierre. Si algo ya está hecho en `origin/2.4`, no lo toques y dilo con la evidencia.
- Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama `2.4` en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, incluye `Part of YAL-587`.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de `~/Yala`, ni datos reales de Jürgen, ni contraseñas/códigos.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, nocturno)

1. **Qué es una compra en cuotas en la nube.** Medido en `origin/2.4` (`CompraEnCuotasService`, `CompraEnCuotasLogic`): UN gasto de la tarjeta, entero, en la fecha de la compra, con `installment_count`, `installment_annual_rate` y `installment_first_due_date`. No hay un registro por cuota. → La web escribe ese único gasto; no genera registros por cuota (el encargo decía «generando los tx_items correspondientes»: gana el modelo de iOS, porque otro modelo rompería la paridad).
2. **Intereses de cada corte.** Los apunta el iPhone al bajar el cambio (`InteresCuotasService.reconciliar` en cada arranque). → La web no los escribe.
3. **«Adelantar / cerrar cuotas».** iOS no tiene adelanto de cuotas de una compra, y la nube no tiene columna para representarlo (prohibido tocar SQL). Lo que iOS sí tiene es «Quitar las cuotas». → `POST /api/cuotas/cerrar` = «Quitar las cuotas» de iOS, con vista previa (cuotas y monto que dejan de repartirse) antes de confirmar. El adelanto real queda como decisión de producto para Jürgen, con card.
4. **Crear.** Campos de iOS: descripción, monto, tarjeta (solo de crédito, sin archivadas ni de sistema), fecha (≤ hoy), subcategoría de gasto (obligatoria), cuotas 2…60, con/sin intereses + TEA %, meses de gracia 0…3 con la fecha de la primera cuota calculada como en iOS (corte y pago de la tarjeta).
5. **Editar.** Como «Editar cuotas» de iOS: cuotas, TEA y gracia. La base se lee de lo guardado (`baseGuardada`); con la misma gracia la primera cuota no se mueve. Fuera: la pregunta «Ya iba en cuotas / La paso ahora», y derivar la TEA desde la cuota del banco.
6. **Fuera, como en iOS:** partes del saldo inicial en cuotas, gastos de grupo, transferencias.
7. **Dónde va el código.** Las rutas en un fichero nuevo `worker/escrituraCuotas.ts` (fuera de `toca:`, pero nuevo: no choca), registradas en `rutasEscritura.ts`; la lista exacta de rutas del test `escritura-personal/base.test.ts` se amplía.
8. **Mobbin.** Sin sesión en Chrome; referencia: el sistema visual de los formularios de planificación de Yala web (`HojaFormPago`).
