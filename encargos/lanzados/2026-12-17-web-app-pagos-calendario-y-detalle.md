Yala
# Yala web: calendario, detalle e historial de Pagos planificados
---
card: YAL-535
toca: webapp/src/client/app/Pagos.tsx, webapp/src/client/app/PagosCalendario.tsx, webapp/src/client/app/PagoDetalle.tsx, webapp/src/client/app/pagos.css, webapp/src/worker/lecturas/pagos.ts, webapp/src/worker/paid.ts, webapp/src/worker/data.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/pagos.ts, webapp/test/pagos-calendario.test.ts, tickets/backlog/2026-12-16-web-app-pagos-calendario-y-detalle.md, tickets/done/2026-12-16-web-app-pagos-calendario-y-detalle.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-direcciones-foco-y-contraste
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 8 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
La web enseña 30 días hacia delante y nada más: no se ve un mes completo, ni lo ya pagado, ni qué trae cada pago.

Dependencias: Yala/web-app-direcciones-foco-y-contraste. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Planning/ScheduledPaymentsListView.swift`, `Yala/App/Views/Planning/ScheduledPaymentDetailView.swift`, `Yala/App/Views/Planning/Components/ScheduledPaymentStatusViews.swift`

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
- Selector de mes y vista de calendario con las marcas de la app (pagado, por pagar, vencido, saltado) y su leyenda.
- Filtros Todos, Recurrentes, Suscripciones e Ingresos; pausados y terminados aparte.
- Detalle: monto, cuenta, categoría, frecuencia, próximas fechas, fechas saltadas, aviso, nota y los registros que lo pagaron.
- Vencidos sin pagar del mes, que hoy no salen.
- Totales del mes: por pagar, pagado y por cobrar.
- Arreglo: una suscripción cuyo próximo cobro está saltado puede enseñar una fecha pasada.
- Sin logos de comercio: van en «No encolar todavía».

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- Un mes con fechas saltadas, semanales y anuales pinta los mismos días que `ScheduledPaymentDateCalculator`.
- «Pagado» coincide con la regla de `paid.ts` en meses pasados y futuros.
- Ninguna suscripción enseña una fecha anterior a hoy.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-pagos-calendario-y-detalle.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo (bypass), sesión nocturna)

1. **Lecturas**: dos rutas nuevas, `/api/pagos/mes?mes=AAAA-MM` y `/api/pagos/detalle?id=`; `/api/pagos` no cambia de forma (lo leen el Panel y los avisos del pie). Recomendado y tomado.
2. **Estado por fecha**: el de `ScheduledPaymentListLogic.rowState` (pagado › saltado › pausado › vencido › hoy › próximo); «pagado» con la regla de `paid.ts` más el único ya terminado.
3. **Totales**: regla de `ScheduledPaymentCalendarLogic.monthTotals` (Pagado, Por pagar, Vencido) + «Por cobrar» de ingresos pendientes; los suma el servidor por filtro, con la tasa de hoy.
4. **Filtros**: Todos / Recurrentes / Suscripciones (pestañas de la app, por `payment_category`) / Ingresos (por tipo). Cambian calendario, lista y totales.
5. **Pausados y terminados**: sección aparte, fuera del calendario; sus fechas pagadas del mes sí cuentan.
6. **Mes y filtro fuera de la dirección** (`navegacion.ts` no está en el `toca:`); el detalle sí, `/pagos/<id>`, en una hoja.
7. **Columnas opcionales** (nota, aviso, monto estimado) en una lectura aparte que puede fallar sin tumbar la pantalla.
8. **Arreglo**: «Próximo» de una suscripción = primera fecha ≥ hoy no saltada ni pagada (24 meses); si no hay, sin fecha.
9. **Logos de comercio**: fuera («No encolar todavía»).
