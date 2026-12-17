---
id: 2026-12-16-web-app-panel-widgets
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-panel-widgets (lote 16 de 23 de la auditoría de Yala web contra la app, YAL-543)
---
# Yala web: el Panel con período y las tarjetas que faltan

Decimosexto de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. El Panel de la web no tenía
período ni filtros, y de las tarjetas de la app solo enseñaba las cinco primeras categorías, el total por pagar y los dos
presupuestos más gastados.

## Qué se pide

- Selector de período con los 9 de la app.
- Tendencias: saldo, entradas y salidas, gasto por día de la semana.
- Distribución: subcategorías, etiquetas, necesidad y «Tu gasto del mes» por comercio.
- Planificación: próximos tres pagos y presupuestos favoritos.
- Filtros por cuenta, necesidad, etiqueta y moneda, con los de Registros.
- Cada tarjeta lleva a su pantalla con el mismo período; se cargan al acercarse.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-panel-widgets.md`), sección «Paso 0 — decisiones».

## Qué se hizo

- **Barra de período y filtros** en el Panel: los 9 períodos (con las flechas y el rango a mano de Registros), la hoja de
  filtros con cuenta, necesidad, etiqueta y moneda («Mostrar solo» y «Ocultar») y los chips. Viven en el historial de la
  pestaña: Atrás los devuelve y la dirección no lleva nada.
- **Tendencias**: saldo acumulado, entradas y salidas por tramo y gasto por día de la semana (con la espera de cuatro
  semanas y el día más caro). Mismas cifras que Estadísticas › Tendencias: se piden a `/api/estadisticas/tendencias` con la
  misma consulta.
- **Distribución**: top categorías, top subcategorías, necesidades y etiquetas (de `/api/estadisticas`, la lista de
  Estadísticas › Distribución) y «Tu gasto del mes» por comercio y por cuenta, port de `GastoDelMesCalculo` en
  `webapp/src/worker/lecturas/panel.ts` (ruta `/api/panel/gasto-del-mes`).
- **Planificación**: los próximos tres pagos sin pagar con el total por pagar, y los presupuestos favoritos en su orden
  (sin favoritos, los dos más gastados).
- Orden y ocultas de la app: la sección Tendencias y las tarjetas de Distribución siguen las preferencias del Panel.
- Cada tarjeta lleva a su pantalla con el período y los filtros; se piden a 300 px de entrar; si una lectura falla, solo
  sus tarjetas dicen «Reintentar». Una cuenta sin registros ve un Panel corto con su explicación.
- Textos en 16 idiomas (`webapp/src/client/i18n/areas/panel.ts`), de `Localizable.strings` y `Cuentas24.strings`; dos
  solo de la web, marcados.

## Paridad

`webapp/test/panel-tarjetas.test.ts` lleva los casos de `GastoDelMesCalculoTests` con sus números (357,50; Wong 160 con
3 compras; ocho comercios → cinco y «otros 3»; junio vacío; solo Visa 60). Diferencias a propósito, en el PR: el mes acaba
hoy (como «Este mes» de la web) y la moneda se traduce a cuentas para Estadísticas, que no filtra por moneda.

## Qué quedó fuera

- Los widgets de Tendencias ocultos en la app (`panelTendenciasHidden`) no se leen: la web enseña las tres.
- «Tipo de cambio» (sección Herramientas): fuera de este lote.
- `seccionesDelPanel` (`preferencias.ts`) compara Planificación por el nombre del widget (`budgets`) y la app guarda el
  valor (`presupuestos`): las ocultas de Planificación no se respetan. Fuera del `toca:`; anotado en el PR.
