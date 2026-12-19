---
id: 2026-12-18-lote-metas-ahorro-y-necesidad-manual
status: done
priority: high
area: "metas, estadisticas, panel, web"
created: 2026-12-18
updated: 2026-12-18
card: YAL-557, YAL-567
source: "encargo 2026-12-18-lote-metas-ahorro-y-necesidad-manual"
---

# Ahorro hacia metas y necesidad puesta a mano: que iPhone y web cuenten igual

Dos fallos de cifras, en los dos lados:

- **YAL-557.** Pasar 1,000 a la cuenta de ahorros desde una cuenta sin metas no llenaba la meta: quedaban «sin asignar».
  La lectura de Metas solo traía los registros de las cuentas con metas, así que de la transferencia solo veía la pata
  que entra y la saltaba como si viniera de otra cuenta de metas.
- **YAL-567.** La necesidad que se pone a mano en un registro (`need_override`) no contaba en la Distribución por
  necesidad ni en los filtros por necesidad del Panel y de Estadísticas: mandaba la de la subcategoría. La Comparativa y
  los presupuestos ya la respetaban.

## Hecho cuando

Transferir 1,000 a Ahorros desde una cuenta sin metas suma 1,000 a la meta en iPhone y web, y la necesidad puesta a mano
manda en Distribución y filtros del Panel, Estadísticas y Registros; con tests en los dos lados.

## Resolución (2026-12-18)

- **Metas, iPhone** (`MetasServicio`): además de los registros de las cuentas con metas, lee la pata que SALE de cada
  transferencia que entra (`patasDeOrigen`, una consulta) y se la da al reparto; con «todas las cuentas» deja también las
  patas de las cuentas sin metas. Entre dos cuentas de metas sigue sin repartir; el reparto sigue topado por el aporte
  mensual. **Web** (`lecturas/metas.ts`): lo mismo, por `transfer_pair_id`, en trozos de 100.
- **Necesidad** (`effectiveNeed`): `NeedTrendHelper`, `InsightsCalculator` y los dos filtros de `PanelViewModel`; fuera del
  toca, por el mismo patrón, `FilterService` (filtro de Estadísticas y Registros), la búsqueda (`GlobalSearchView`) y el
  punto de color de «Recientes» (`RecentRecordsWidget`). **Web**: `necesidadDe` de Estadísticas recibe `need_override`, y
  el filtro de `lecturas/registros.ts` (fuera del toca) lo mira antes que la subcategoría.
- Tests: `YalaTests/Metas24/AhorroTransferencia/`, `YalaTests/NecesidadManual/`, `webapp/test/metas.test.ts`,
  `webapp/test/lote-necesidad-manual/`. Mutantes: revertir cada arreglo de la web pone rojos sus casos.
