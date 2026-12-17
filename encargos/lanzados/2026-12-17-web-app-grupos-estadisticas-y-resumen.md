Yala
# Yala web: estadísticas, presupuesto y resumen para compartir de un grupo
---
card: YAL-547
toca: webapp/src/client/app/Grupos.tsx, webapp/src/client/app/GrupoEstadisticas.tsx, webapp/src/client/app/GrupoResumen.tsx, webapp/src/client/app/grupo-estadisticas.css, webapp/src/client/app/api.ts, webapp/src/worker/groups.ts, webapp/src/worker/lecturas/grupoEstadisticas.ts, webapp/src/client/i18n/areas/grupo-estadisticas.ts, webapp/test/grupo-estadisticas.test.ts, tickets/backlog/2026-12-16-web-app-grupos-estadisticas-y-resumen.md, tickets/done/2026-12-16-web-app-grupos-estadisticas-y-resumen.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-grupos-detalle-completo
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 20 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
La app tiene una pestaña Estadísticas por grupo, un presupuesto y un resumen para mandar. La web, nada de eso, y los datos ya le llegan.

Dependencias: Yala/web-app-grupos-detalle-completo. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Groups/GroupStatsView.swift`, `Yala/App/Logic/GroupBudgetLogic.swift`, `Yala/App/Logic/GroupShareableSummaryLogic.swift`, `Yala/Utils/GroupsExportBuilder.swift`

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
- Pestaña «Estadísticas»: total, mi parte, quién hizo más pagos, categorías y por mes, por divisa.
- Presupuesto del grupo en lectura (`budget_limit_amount`): gastado, límite y estado.
- Resumen para compartir como texto e imagen, en tercera persona (nunca «Yo» ni «Me deben»), armado en el navegador.
- Exportar los gastos del grupo a CSV.

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Casos de `GroupStatsViewModelTests`, `GroupBudgetLogicTests` y `GroupShareableSummaryLogicTests` pasados a vitest.
- El total por categorías es el total del grupo.
- El resumen no contiene «Yo», «Me deben» ni sus equivalentes en los 16 idiomas.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-grupos-estadisticas-y-resumen.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en semi; lo menor lo decide la sesión)

1. **Dependencia**: el PR de «grupos detalle completo» ya está en `origin/2.4` (medido al arrancar). Se arranca sin esperar.
2. **Sin endpoint nuevo**: `app.ts`/`rutas.ts` no están en el `toca:`. Todo viaja en `/api/grupos/detalle`, que gana `yo`, `tasas` (1 X en la divisa del grupo), `presupuesto`, `resumen`, `miBalance` y, en cada gasto, `pagadoPorClave` y `miParte`.
3. **Dónde se calcula**: el presupuesto y el resumen, en el Worker (no dependen del período). Las estadísticas, en el navegador con la misma función pura de `lecturas/grupoEstadisticas.ts`, porque el período depende del «hoy» local de la persona.
4. **«Todas» las divisas**: la app convierte las categorías a la divisa preferida; el detalle no la conoce (y una cuenta «solo Grupos» no la tiene). Se usa la del grupo, que es el respaldo de la app. Diferencia declarada en el PR.
5. **Presupuesto**: tarjeta arriba de la pestaña «Gastos», como la app (`GroupRecordsView.budgetCard`). Si falta la columna `budget_limit_amount`, no hay tarjeta y el resto carga.
6. **Resumen y CSV**: dos botones arriba de la pestaña «Estadísticas». El resumen se abre en una hoja con la imagen (canvas, en el navegador), «Copiar texto», «Descargar imagen» y, si el navegador puede, «Compartir». El texto sigue el orden del `accessibilitySummary` de la app.
7. **CSV**: el formato de `GroupsExportBuilder` (cabeceras traducidas, gastos, pagos y «Mi balance» por divisa), solo de este grupo.
8. **Textos**: los de la app (`groups.stats.*`, `groups.budget.*`, `groups.shareableSummary.*`, `export.groups.*`, `common.all`, `export.title`); solo «Descargar imagen» y «Copiar texto» son de la web.
