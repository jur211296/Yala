---
id: 2026-12-16-web-app-grupos-detalle-completo
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-grupos-detalle-completo (lote 10 de 23 de la auditoría de Yala web contra la app, YAL-537)
---
# Yala web: cada gasto de grupo con su reparto, buscar y leer bien en celular

Décimo de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. Un gasto de grupo no se abría:
no se sabía cuánto le tocó a cada uno. En el celular, «Por persona» cortaba las cifras.

## Qué se pide

- Detalle de un gasto: quién pagó, cuánto le toca a cada persona, categoría, nota, fecha y si está saldado.
- Buscar dentro del grupo y gastos agrupados por día.
- «Por persona» en el celular: una fila por persona con el saldo a la derecha.
- Archivados en una sección plegable con su contador.
- Avisos del grupo: archivado, pago por confirmar y quién tiene que confirmarlo.
- Pagos con su tipo: préstamo o pago de deuda.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-grupos-detalle-completo.md`), sección «Paso 0».

## Qué se hizo

- **Cada gasto se abre** en una hoja (como `GroupExpenseDetailSheet`): el importe, «descripción · día», las marcas
  «Saldo inicial» y «Saldado», «Tu parte» con su frase (`GroupExpenseAmountResolver`), «Reparto» con su tipo (partes
  iguales, monto exacto, porcentaje, proporciones, todo tuyo, todo de X, personalizado) y lo que le toca a cada persona
  (primero quien pagó, con «Pagó …» debajo, aunque no tenga parte), y la categoría y la nota.
- **El reparto lo calcula el servidor** (`webapp/src/worker/groups.ts`, `repartoDe` y `tipoDeReparto`, este último
  portado de `GroupSplitLabelLogic`). Las partes no se redondean, así que suman el importe. Lo abierto va en el estado de la
  navegación, no en la dirección.
- **Buscar dentro del grupo**, en la pestaña Gastos: cada palabra en la descripción, la nota, la categoría o quien pagó,
  sin mayúsculas ni tildes. Los gastos van bajo la cabecera de su día. Lo buscado no va en la dirección.
- **«Por persona» en el celular**: sin sitio para la tabla, una fila por persona con el saldo a la derecha y «Pagó · Le
  toca» debajo. Cierra `2026-11-16-web-grupos-por-persona-corta-cifras-en-celular`.
- **Archivados** al final de la lista, plegados tras «Ver archivados (n)». Se despliegan solos si lo abierto está ahí.
- **Avisos del grupo**: «Grupo archivado» con «Solo un administrador puede desarchivarlo» (o, si administras, que puedes
  desde el iPhone), y por cada pago sin confirmar quién tiene que confirmarlo (`SettlementSaldar23Logic`: quien recibe).
- **Cada pago dice su tipo**: «Préstamo» o «Pago».
- Textos en `webapp/src/client/i18n/areas/grupos.ts`, 16 idiomas, de los `.lproj` de la app salvo dos nuevos.

## Cómo se comprobó

- `npm run typecheck`, `npm test` (779, 15 nuevas en `test/grupos-detalle.test.ts`) y `npx vite build`, en verde.
- Las pruebas fijan: el tipo del reparto con los casos de `GroupSplitLabelLogicTests`; que las partes suman el importe en
  cada gasto; quien pagó sin parte sale primero con 0; dos partes de una persona se suman; «hotel» encuentra por
  descripción y por nota, sin mayúsculas ni tildes; los gastos por día; «Tu parte» en sus cuatro casos; y el préstamo.
- Servidor de ejemplo: lista, saldos, gastos, pagos, un gasto abierto, «hotel» buscado y archivados, en claro y oscuro a
  390, 820 y 1280 px. Un guion recorrió a 390 px las seis pantallas en los 16 idiomas: ninguna cifra cortada.

## Quedó fuera

- **La cuenta personal enlazada** del detalle de la app: la web no tiene el puente del iPhone.
- **Escribir**: confirmar un pago o desarchivar siguen en el iPhone; los avisos lo dicen.
- **axe** no se corrió: no está instalado en la máquina y el encargo no deja añadir dependencias. Se miró a mano: la
  búsqueda tiene rótulo, cada gasto es un botón y el plegable dice si está abierto.
