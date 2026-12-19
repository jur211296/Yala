---
id: 2026-12-18-web-boleta-dividida-reparto-exacto
status: done
priority: low
area: web
created: 2026-12-18
updated: 2026-12-18
card: YAL-597
source: encargo 2026-12-18-web-boleta-dividida-reparto-exacto (hallazgo de la noche del 17 al 18-dic, autorizado por Jürgen el 18-dic)
---

# Una boleta dividida en la web queda como UN gasto del grupo con reparto exacto, como en el iPhone

## Qué cambia para quien usa Yala

- **Dividir una boleta en Yala web, dentro de un grupo:** si a cada persona le toca algo distinto, se guarda un solo gasto con la parte exacta de cada una. Antes quedaban varios gastos («La Lucha (1/3)», «(2/3)», «(3/3)») de reparto igual. Ahora se ve igual que el «Desde un recibo» del iPhone.
- El paso «Reparto» ya no avisa «Se guarda como N gastos del grupo».

## Qué se tocó

- `gateway/src/web/groupsWriter.ts`: `addWebExpense` acepta `parts` (la parte exacta de cada miembro). Se valida al céntimo: suma igual al total, sin negativos, sin repetidos, solo miembros activos, hasta 50. Las mismas puertas que el reparto igual (rol `yala_web`, límite por cuenta, grupo archivado, divisa, importe). Escribe `split_type: exact`. Canario `webGroupsWritten` con detalle `expense:exact`.
- `webapp/src/worker/groupsWrite.ts`: `gastoExacto`, `gatewaySinRepartoExacto` y `escribirGastoExacto`. El tipo `WebExactExpenseCall` va sin `participants`.
- `webapp/src/worker/app.ts`: `/api/grupos/gasto-exacto` llama a `escribirGastoExacto`.
- `webapp/src/client/app/DividirBoleta.tsx`: quitado el aviso «Se guarda como N gastos».
- Pruebas: 5 casos nuevos en `gateway/test/web.groupsWriter.test.ts`; 2 nuevos y 1 adaptado (gateway viejo) en `webapp/test/paridad/dividir-boleta.test.ts`.

## Compatibilidad y despliegue

- La base no cambia: `web_add_group_expense` (web3_02) ya acepta cuotas distintas que sumen el total, y no mira `split_type`.
- El gasto exacto viaja **sin** `participants`. Un gateway anterior responde `invalid`/`participants` sin escribir nada, y la web vuelve al camino viejo de varios gastos con reparto igual. Así el orden de despliegue no rompe nada.
- **Dan despliega primero el gateway y después la web.**

## Decidido sin consultar

- La señal de «gateway viejo» es su rechazo `invalid`/`participants`, no una prueba aparte: no gasta otra llamada en el gateway nuevo y la del viejo no escribe nada.
- El gateway acepta partes en 0 (igual que editar un gasto); la web ya exige más de 0 a cada persona.
- La clave `variosGastos` de `webapp/src/client/i18n/areas/grupos.ts` queda sin uso: el fichero estaba fuera del `toca:`.

## Cómo se probó

- Gateway: `npm test` (1361 en verde) y `tsc`.
- Webapp: `typecheck`, `vite build` y `dividir-boleta.test.ts` (22/22).
- Mutantes: si la web no reconoce el gateway viejo, cae su prueba; sin la comprobación de la suma, cae la del gateway.
