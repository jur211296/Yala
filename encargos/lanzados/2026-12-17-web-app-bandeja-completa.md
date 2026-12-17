Yala
# Yala web: la Bandeja dice de dónde viene cada gasto y qué le falta
---
card: YAL-541
toca: webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/client/app/bandeja.css, webapp/src/worker/lecturas/bandeja.ts, webapp/src/worker/data.ts, webapp/src/worker/app.ts, webapp/src/client/i18n/areas/bandeja.ts, webapp/test/bandeja.test.ts, webapp/test/fakes.ts, webapp/supabase/web5_01_bandeja_columnas.sql, webapp/supabase/web5_01_rollback.sql, tickets/backlog/2026-12-16-web-app-bandeja-completa.md, tickets/done/2026-12-16-web-app-bandeja-completa.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-lo-roto-y-base
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 14 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
La Bandeja de la web llama «Manual» a lo que trajo tu IA o un estado de cuenta, no separa por tipo ni por día y solo dice «Falta completar».

Dependencias: Yala/web-app-lo-roto-y-base. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** Sí: `web5_01`, lo aplica Dan (staging y producción). Este lote lleva SQL: escribe el archivo y su marcha atrás, NO lo apliques; lo aplica Dan. Sin aplicarlo, la web sigue funcionando. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/Models/DraftSourceType.swift`, `Yala/App/ViewModels/InboxViewModel.swift`, `Yala/App/Views/Inbox/InboxDraftRowView.swift`, `Yala/App/Logic/InboxDraftSourceName.swift`

### Reglas comunes a todos los lotes de la web
- Base `origin/2.4`, rama y PR en auto-merge. Cada lote nace cuando su dependencia ya entró en `2.4`.
- **Solo lectura.** Ningún lote escribe en la sincronización ni añade operaciones de escritura. Crear y editar sigue en el iPhone, y la pantalla lo dice.
- `shared-core/`, `gateway/`, `mcp/`, `Yala/`, `YalaTests/` y `qa/` se leen y se importan; no se cambian. Un cálculo que falte se porta en `webapp/src/worker/lecturas/`. El núcleo ya exporta casi todo: `loadLookup`, `loadTxInRange`, `loadRates`, `summarize`, `distribution`, `statsPeriods`, `budgetPeriod`, `paymentDatesInMonth`, `convertOn`.
- **Paridad:** los casos salen de los tests de Swift que se citan, con los mismos números. Si una cifra no se puede igualar, se dice en el PR.
- Textos en los 16 idiomas, en el archivo de área que crea el lote 1. El vocabulario es el de la app: buscar la clave en `Yala/**/*.lproj` antes de inventar un texto.
- Sin dependencias nuevas. Gráficas en SVG propio, con tabla equivalente para lectores de pantalla.
- Cada pantalla nueva trae vacío, carga y error con «Reintentar», y se mira en claro y oscuro a 390, 820 y 1280 px.
- Importes y textos buscados nunca van en la dirección ni en el título de la pestaña.
- Si falta una columna o un permiso en la nube, el resto de la pantalla carga.
- Verificar con `npm run typecheck`, `npm test` y `npx vite build` en `webapp/`. El trabajo `webapp` del CI no es requisito para mergear: si no se corre en local, un rojo entra.
- Capturas con el servidor de ejemplo de `docs/web-app/parecida-a-la-app/herramientas/`, copiado al scratchpad. Está fuera del `toca:`: no se commitea ahí.
- Sin simulador, sin cuentas reales y sin desplegar.

## Qué se pide
- Orígenes que faltan: tu IA (`aiConnector`, con el nombre que trae la evidencia) y estado de cuenta (`bankStatement`). Un origen desconocido no se llama «Manual».
- Filtros Pendientes, De tu IA y Archivados; secciones por la fecha del gasto, como la app (hoy ordena por llegada).
- Qué falta exactamente en cada uno: cuenta, categoría, importe o fecha.
- Detalle de un pendiente en lectura: evidencia, confianza, etiquetas y, si es de grupo, grupo y quién lo apuntó.
- Unidos y posibles duplicados señalados.
- Archivo SQL `web5_01_bandeja_columnas.sql` y su marcha atrás con las columnas que la web no puede leer hoy (`account_ref`, `subcategory_ref`, `tag_refs`, `confidence_*`, `cached_subcategory_icon`, `cached_category_color_hex`, `origin_*`, `join_record_raw`, `split_group_zone_id`). Nunca `raw_text`. **Lo aplica Dan.**
- Sin ese permiso, se pide la lista de columnas de hoy y la Bandeja funciona como ahora.

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Cada caso de `DraftSourceType` tiene etiqueta en los 16 idiomas; una prueba compara las dos listas.
- Con las columnas nuevas sin permiso, la Bandeja carga.
- `raw_text` no aparece en el SQL ni en el código.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-bandeja-completa.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

Medido antes de decidir: la dependencia `web-app-lo-roto-y-base` entró en `2.4` (PR #1523, mergeado); la rama nace de `origin/2.4` al día (433fb187f2).

1. **El registro de unión (`join_record_raw`) NO se concede tal cual.** Medido en `Yala/App/Logic/InboxJoinRecord.swift`: cada miembro absorbido guarda su `rawText`. Conceder la columna daría al rol de solo lectura (compartido con el conector de IA) el texto crudo por la puerta de atrás, contra el «nunca `raw_text`» del propio encargo y de `web1_01`. **Decidido:** `web5_01` crea la vista `inbox_draft_joins` (dueña `postgres`, `security_barrier`, filtra `user_id = auth.uid()`) que devuelve solo `source_type_raw`, `evidence` y si traía importe de cada miembro. La web lee la vista; la columna no se concede.
2. **Columnas de `web5_01`:** las del encargo menos `join_record_raw` (va por la vista): `account_ref`, `subcategory_ref`, `tag_refs`, `confidence_amount/date/merchant/subcategory`, `cached_subcategory_icon`, `cached_category_color_hex`, `origin_reason_key/actor_name/group_name`, `split_group_zone_id`. `origin_*` = los tres `origin_` que emite la app (`EntityEmissionMap`).
3. **Sin permiso:** la lectura prueba con las columnas nuevas y, con 42501/42703/400/403/404, repite con las de `web1_01`. La vista y los registros para «Ya registrado» son opcionales: si fallan, la Bandeja sale sin ellos.
4. **Origen desconocido:** «Automatización», el nombre genérico que la app da a una fuente desconocida de un pendiente unido. Nunca «Manual».
5. **Avisos del banco:** se portan también (`BankNoticeOrigin`: «Aviso de BCP», «Aviso del banco», «No entendimos este aviso»); sin eso seguirían saliendo como «Automatización».
6. **Qué falta:** `needs_user_input` (cuenta, categoría, monto) + «Monto» sin importe + «Fecha» sin fecha. Etiquetas con los sustantivos de la app (`transaction.account` …).
7. **«Ya registrado» (posible duplicado):** regla de `InboxDuplicateCheck.findDuplicate`. Diferencia asumida: la web no lee `approved_transaction_ref`, así que para Apple Pay y correo del banco (fuentes de «una vez por pago») no señala nada, en vez de arriesgar un falso duplicado. Se dice en el PR. «¿Es el mismo gasto?» entre dos pendientes (`InboxSameExpensePairing`) queda fuera: es una pregunta que se contesta en el iPhone.
8. **Archivados:** ruta nueva `GET /api/bandeja/archivados` (una línea en `rutas.ts`, fuera del `toca:`; es la línea que el plan de lotes ya prevé en todos). Tope 200, como los pendientes, con aviso si hay más.
9. **Forma de `/api/bandeja`:** aditiva. Cada pendiente trae sus columnas de siempre más `origen`, `dia`, `falta`, `cuenta`, `categoria`, `etiquetas`, `confianza`, `grupo`, `unidoCon`, `yaRegistrado`. `Shell` y el contador no cambian. `data.ts` delega en `lecturas/bandeja.ts`.
10. **Secciones por día:** en la zona horaria guardada de la persona (`zoneOf`), por `date ?? created_at`, como `groupedDrafts`.
11. **Detalle:** dentro de la propia hoja de la Bandeja (`BandejaDetalle.tsx`), con «Atrás»; en lectura, y dice que se completa en el iPhone.
12. **Textos:** área `i18n/areas/bandeja.ts` con las claves de la app en los 16 idiomas; solo cinco son de la web (nota de solo lectura, «Confianza», «Lo que llegó», etiqueta de filtros, aviso del tope), traducidos a mano.
13. **Fakes:** `FakeSupabase` aprende columnas sin permiso (`deniedColumns`) para probar la Bandeja sin `web5_01`.
