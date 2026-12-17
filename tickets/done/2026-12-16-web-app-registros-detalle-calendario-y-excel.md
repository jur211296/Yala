---
id: 2026-12-16-web-app-registros-detalle-calendario-y-excel
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-registros-detalle-calendario-y-excel (lote 15 de 23 de la auditoría de Yala web contra la app, YAL-542)
---
# Yala web: detalle completo del registro, calendario y exportar a Excel

Lote 15 de los 23 de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. El detalle de un registro en la web
no decía a qué cuenta fue una transferencia ni con qué tasa se convirtió; no había calendario y solo se exportaba a CSV.

## Qué se pide

- Detalle: hora, origen y destino de una transferencia, importe en tu divisa y tasa, reparto («Tu parte»), cuotas, pago
  planificado y meta a la que pertenece.
- Vista calendario del mes con gasto e ingreso por día; tocar un día lo filtra.
- Exportar a Excel (recomendado, como en la app) o CSV, eligiendo columnas. El `.xlsx` se arma en el navegador.
- Hasta tres etiquetas por fila y «+N», como la app.
- Total del día con «tu parte» de un gasto de grupo: medir y arreglar (cierra
  `2026-11-16-web-gasto-de-grupo-en-el-total-del-dia`).

Las decisiones del Paso 0 viajan en el cuerpo del PR.

## Parte (2026-12-17)

**Qué cambia para quien usa la web.** El detalle de un registro dice la hora, de qué cuenta salió y a cuál fue una
transferencia, el importe en tu moneda con su tasa («TC: 3.7553»), «Pagaste · Tu parte · Te deben» de un gasto de grupo,
las cuotas («6 cuotas · Cuota 2 de 6»), el pago planificado y la meta. Registros tiene vista Calendario (gasto por día con
barra y cifra corta, punto de ingreso, leyenda «Días con ingresos»; tocar un día enseña su lista). «Exportar» abre «Llévate
tus registros»: Excel (recomendado) o CSV, con las columnas de la app. Hasta tres etiquetas por fila y «+N».

**El total del día con un gasto de grupo.** Medido: el resumen del servidor ya suma tu parte (90 pagados entre tres → 30;
test `registros-detalle.test.ts`). Lo que contaba el importe entero era el respaldo de la página cuando falla el resumen:
ahora no enseña total en un día con gasto de grupo. Resuelve `2026-11-16-web-gasto-de-grupo-en-el-total-del-dia`, que sigue
en backlog porque moverlo no estaba en el `toca:` de este lote.

**Probado.** `npm run typecheck`, `npm test` (969, 36 nuevos en `registros-detalle.test.ts` y `xlsx.test.ts`) y
`npx vite build`, en verde. El `.xlsx` generado se abrió con openpyxl y LibreOffice: cabeceras, números, fechas como fecha y
textos con tildes, bien. Capturas antes/después en claro y oscuro a 390, 820 y 1280 px con la maqueta.

**Quedó fuera.** La columna «Tarjeta» (la app solo la ofrece con una tarjeta de varias divisas); el nombre del grupo en el
detalle (la web no lee la nube de Grupos); abrir el Excel en Numbers o Excel de verdad y reimportarlo en la app (sin
simulador en este lote: lo prueba Jürgen).
