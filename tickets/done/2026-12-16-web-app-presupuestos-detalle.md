---
id: 2026-12-16-web-app-presupuestos-detalle
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-presupuestos-detalle (lote 9 de 23 de la auditoría de Yala web contra la app, YAL-536)
---
# Yala web: abrir un presupuesto y ver en qué se fue

Noveno de los 23 lotes de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. Un presupuesto era una tarjeta que
no se abría: no se veía qué registros lo componen ni cómo fue el mes pasado.

## Qué se pide

- Detalle: gastado, límite, lo que queda por día, línea acumulada del período, desglose por subcategoría y sus registros.
- Períodos anteriores con el selector de la app.
- Gráficas: gastado frente a límite por período.
- Favoritos y orden de la app (`is_favorite`, `favorite_order`) y límite por regla (`limit_rule`).
- Qué cuenta: cuentas, categorías, etiquetas y si incluye compartidos.
- «Último día» y «Cerrado» con la zona guardada, no la del navegador.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-presupuestos-detalle.md`), sección «Paso 0». Sesión nocturna: las
diez decisiones se contestaron solas con el default sensato.

## Qué se hizo

- **Cada tarjeta abre su detalle** en una hoja, en `/presupuestos/<id>` (Atrás y Esc la cierran). Arriba, ‹ período › con
  los rótulos de la app («Este mes», «Mes pasado»…); un «único» no se mueve. Después: lo que queda en grande, «Gastado X de
  Y», la barra con su estado, el porcentaje y los días, el cupo del día (`DailyAllowanceLogic`), la línea acumulada con el
  límite, el historial de 6 períodos (tocar una barra lo elige), el desglose por subcategoría (tocar una filtra sus
  registros), los registros que cuentan y «¿Qué gastos cuenta?». Las dos gráficas son SVG propio con su tabla para lectores.
- **Las cifras son del núcleo.** El período sale de `budgetPeriod` aplicado a un día de ese período; qué registro cuenta lo
  decide `budgetStatuses` con ese registro solo; el desglose reparte los céntimos por mayor resto y suma lo gastado de la
  tarjeta.
- **La lista**: estrella de favorito, orden por nombre dentro de cada sección (como la app), regla del límite y «Último
  día» / «Cerrado» con el `hoy` del servidor en la zona guardada.
- Lecturas: `webapp/src/worker/lecturas/presupuestos.ts`, ruta nueva `/api/presupuestos/detalle?id=&desplazamiento=`.
  Favoritos y regla se leen aparte: si la nube no deja, la pantalla sale sin ellos.

## Cómo se comprobó

- `npm run typecheck`, `npm test` (762, 24 nuevas en `test/presupuestos-detalle.test.ts`) y `npx vite build`, en verde.
- Las pruebas fijan lo que pedía el encargo: el desglose suma lo gastado (con dólares y céntimos que no cuadran), cada
  período anterior es `budgetPeriod` del núcleo en el día anterior al siguiente (semanal, mensual, anual, 14 pasos atrás) y
  la ruta manda `hoy` en la zona guardada (Honolulu y Lima, con UTC en otro día).
- Servidor de ejemplo: lista y detalle en claro y oscuro a 390, 820 y 1280 px; axe limpio y sin desborde en las 12.

## Quedó fuera

- **El límite por regla no da la cifra de la app**: depende de la proyección del Flujo de caja, que no está en la web. Se
  dice la regla y un aviso; la cifra sigue el monto escrito.
- **Los días no coinciden con la app**: la web dice «16 días» y «Último día» (`dias_restantes` del núcleo, como pide el
  encargo); la app cuenta hoy y dice «17 días» y «1 día» (`BudgetPeriodInterval.daysLeft`). El cupo del día sí cuenta hoy,
  como la app. Igualarlos toca `shared-core`.
- La búsqueda (⌘K) encuentra el presupuesto pero no abre su detalle (`Busqueda.tsx`, fuera del lote).
- El período elegido no va en la dirección: al recargar, vuelve al de hoy.
