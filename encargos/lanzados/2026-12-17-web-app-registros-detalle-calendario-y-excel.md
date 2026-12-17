Yala
# Yala web: detalle completo del registro, calendario y exportar a Excel
---
card: YAL-542
toca: webapp/src/client/app/Registros.tsx, webapp/src/client/app/RegistrosCalendario.tsx, webapp/src/client/app/FilaRegistro.tsx, webapp/src/client/app/registro.ts, webapp/src/client/app/calendario.css, webapp/src/client/app/csv.ts, webapp/src/client/app/xlsx.ts, webapp/src/client/app/api.ts, webapp/src/worker/lecturas/registros.ts, webapp/src/client/i18n/areas/registros-detalle.ts, webapp/test/registros-detalle.test.ts, webapp/test/xlsx.test.ts, tickets/backlog/2026-12-16-web-app-registros-detalle-calendario-y-excel.md, tickets/done/2026-12-16-web-app-registros-detalle-calendario-y-excel.md
cierre: cierra-sola
esfuerzo: high
depende: Yala/web-app-registros-filtros-y-busqueda
escrito: 2026-12-16
pruebas-ui: no
---

Escrito: 2026-12-16 21:03 Lima, en el chat de Frank. Si lees esto más de 7 días después, o si la sesión arranca mucho más tarde, verifica primero contra origin/2.4 que lo descrito siga igual (y que el lote no esté ya hecho, en parte o entero, por otro PR) antes de tocar nada.

Jürgen autorizó el 16-dic (en chat) encolar todo lo pendiente de Yala web, de forma autónoma, en un segundo carril en paralelo al barrido y al build 5 de iOS. Este es el lote 15 de 23 de la auditoría del 16-dic (PR #1522; lista completa en docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md, mapa visual en docs/web-app/auditoria-2026-12-16/index.html). Unas 2 h. Esta sesión SOLO toca webapp/ y su ticket: nunca código de iOS.

## Contexto
El detalle no dice a qué cuenta fue una transferencia ni con qué tasa se convirtió. No hay calendario y solo se exporta a CSV.

Dependencias: Yala/web-app-registros-filtros-y-busqueda. Antes de tocar nada, comprueba en origin/2.4 que sus PR ya entraron (PR en auto-merge); si alguno aún no entró, espera a que entre (revisa cada pocos minutos con git fetch y gh pr list) y rebasa sobre 2.4.
**Despliegue:** Sí, del Worker (Dan). **SQL:** No. Este lote no lleva SQL. Ninguna sesión despliega: Dan despliega el Worker.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Records/TransactionDetailSheet.swift`, `Yala/App/Views/Records/Components/RecordsCalendarView.swift`, `Yala/Utils/TransactionsExportService.swift`, `Yala/App/Logic/ExportRecordsLogic.swift`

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
- Detalle: hora, origen y destino de una transferencia, importe en tu divisa y tasa, reparto («Mi parte»), cuotas, pago planificado y meta a la que pertenece.
- Vista calendario del mes con gasto e ingreso por día; tocar un día lo filtra.
- Exportar a Excel (recomendado en la app) o CSV, eligiendo columnas. El `.xlsx` se arma en el navegador, sin dependencia nueva.
- Hasta tres etiquetas por fila y «+N», como la app.
- Total del día con «mi parte» de un gasto de grupo: medir y arreglar (cierra el ticket `2026-11-16-web-gasto-de-grupo-en-el-total-del-dia`).

## Qué NO hay que tocar
- Solo se cambia lo declarado en toca:. Nunca webapp/ ni tickets/ enteros; nunca Yala/, YalaTests/, YalaUITests/, qa/, shared-core/, gateway/, mcp/, panel/, Web/ ni marketing/ (solo lectura e import).
- Nada de producción, despliegues (Worker, gateway, Supabase), SQL aplicado ni App Store Connect. Nada de escribir en la sincronización: la web sigue en solo lectura.
- Datos reales de Jürgen: no se tocan. Sin cuentas reales; nada de cerrar ni abrir sesiones reales. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Sin gasto extra: nada de API de pago ni créditos de uso fuera del plan de Claude.
- No agregues dependencias nuevas.

## Cómo se sabe que está bien
- El Excel abre en Numbers y Excel con las cabeceras de `TransactionsExportService` y vuelve a entrar por «Importar» de la app.
- El total de un día del calendario es el de la cabecera de ese día.
- Un gasto de grupo pagado por mí entre tres cuenta un tercio en el total, si así lo hace `DailySpendingCalculator`.

Verificación sola, antes de abrir el PR, en webapp/: npm run typecheck, npm test y npx vite build, los tres en verde. Si no corres alguno, dilo en el PR.

## Pruebas y dispositivos
Sin simulador ni iPhone (pruebas-ui: no). Capturas con el servidor de ejemplo, claro y oscuro a 390, 820 y 1280 px.

## Entrega
- Al empezar, crea tickets/backlog/2026-12-16-web-app-registros-detalle-calendario-y-excel.md; al cerrar, muévelo a tickets/done/.
- PR contra 2.4 con el ticket, en auto-merge, sin esperar CI ni otros PR. Sin firma de IA en commits ni PR.
- Artifact visual de Claude como entregable (no Markdown ni PDF), con capturas de antes y después; el cierre lo enlaza.
- cierra-sola: termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass; sesión nocturna)

1. **Sin rutas nuevas.** `webapp/src/worker/rutas.ts` está fuera del `toca:`: el detalle sale de la lectura de un registro (`/api/registros?id=…&detalle=1`) y las columnas del archivo de la misma lista (`…&exportar=1`).
2. **Detalle como `TransactionDetailSheet`:** tipo; transferencia con origen y destino (la cuenta propia es el origen si el importe es negativo; pareja ausente o ambigua → solo el lado propio); cuenta y cuotas; categoría; necesidad; etiquetas (3 y «+N»); tipo de cambio («≈ importe» y «TC: tasa»; conversión sin escribir → solo con la tasa exacta del día, si no «sin tasa del día»); «Pagaste · Tu parte · Te deben» (`GroupExpenseBreakdownLogic`) o «Monto total»; pago planificado por su nombre. Además, lo que pide el encargo y la app no pinta: la hora (se omite si es la medianoche exacta, la de un registro de solo fecha) y las metas (la de su `meta_ref` de uso o las metas cuya cuenta es la del registro).
3. **Lo que falte en la nube no tumba el detalle:** columnas de 2.4 (`installment_*`, `meta_ref`), metas sin permiso y pagos planificados se leen aparte; si fallan, esa fila no sale.
4. **Sin nombre de grupo:** la web no lee la nube de Grupos.
5. **Calendario:** botón Lista/Calendario junto a los filtros; mes del período con flechas dentro de él; cada día con su gasto (barra y cifra corta) y un punto si entró dinero, leyenda «Días con ingresos». Cifras del resumen del servidor (`dias` y, nuevo, `entradas`): las mismas de la cabecera del día. Tocar un día pide la lista de ese día y enseña «Gastaste … · Entró …»; otra vez, vuelve al período. La vista vive en la pestaña (`sessionStorage`), no en la dirección.
6. **Exportar:** hoja con Formato (Excel «Recomendado»; Texto (CSV) «Para otras apps») y Columnas en el orden de `ExportColumn`, todas encendidas y sin «Tarjeta» (la app solo la ofrece con una tarjeta de varias divisas). `.xlsx` como `XLSXWriter`: hoja «Registros» en el idioma, cabecera en negrita, importes y tasas como número, fecha como fecha de Excel; ZIP sin comprimir con CRC, sin dependencias. Nombre `Yala_Registros_17-dic-2026.xlsx` (`ExportRecordsLogic.fileName`).
7. **Total del día con gasto de grupo:** el resumen del servidor ya suma «tu parte»; el respaldo de la página (cuando el resumen falla) sumaba el importe entero: ahora no enseña total en un día con gasto de grupo.
