---
id: 2026-12-05-tirones-2-3-1-arranque-y-pagos
status: done
priority: high
area: "performance, widgets, scheduled-payments"
created: 2026-12-05
updated: 2026-12-05
card: tablero-tirones-2-3-1-5-arranque-pagos-planifica-23dw
source: "docs/rendimiento-2-3-1/encargos/05-arranque-y-pagos.md (serie de tirones de 2.3.1, pedido de Jürgen del 4-dic-2026)"
---

# Tirones 2.3.1 · 5 — Arranque, Pagos planificados y el esqueleto de 20 s

## Qué cambia para la persona

- **Al abrir la app**, el Panel enseña sus cifras ~0,25 s antes: 2,3 s en el iPhone 14 con 3.100 registros (antes,
  2,5 s). La foto de los widgets y el índice de Spotlight ya no compiten con su primer cálculo. Los widgets y la búsqueda
  del sistema se ponen al día igual, solo un poco después.
- **Al entrar en Pagos planificados**, la pantalla se congela menos: ~500 ms en vez de ~700 ms. «Pagos que se repiten» y
  los avisos de subida de precio y de baja aparecen un cuadro después de pintar, con el mismo contenido.
- Sin cambios en los datos, en la nube ni en lo que se ve.

## Qué se hizo

- `Logic/FotoWidgetsArranque/PanelConCifras.swift`: una puerta que el Panel abre al terminar su primer cálculo
  (`PanelViewModel.finishRecalculation`). Tiene un techo de 6 s contado desde la primera espera, por si no hay Panel que
  calcule (solo grupos, bienvenida, almacén que espera a la nube).
  - `WidgetDataCache` espera a la puerta antes de `rebuildPendingInStages`. `flushPendingUpdate`, el paso a segundo
    plano, no espera.
  - `SpotlightIndexService` espera a la puerta antes de reconciliar.
- `SubscriptionBrandCatalog.matchKeys`: el nombre y los alias de cada marca se normalizan una vez, con el mismo orden y
  el mismo desempate. `RecurringPaymentDetector.brandMerchantAliases` hace lo mismo para los alias de comercio.
- `RecurringPaymentChanges`: cada nombre de cobro se normaliza y busca su marca una vez por detección.
- `Logic/PagosRecurrentes/RefrescoTrasPintar.swift`: «Pagos que se repiten» (`RecurringProposalsBanner`) y los avisos
  (`RecurringChangesCards`) piden su detección un cuadro después de pintar, con el contexto atado al almacén
  (`BoundStoreContext`). Dos peticiones seguidas dan un solo trabajo.
- Sentry: sin cambios. Jürgen decidió dejar encendido el seguimiento de cuelgues.
- Tests: `YalaTests/TironesArranquePagos231/`, con 13 casos.
  - Paridad del índice de marcas contra el algoritmo anterior, con más de 300 nombres.
  - La puerta: marcar, techo y varios esperando.
  - El refresco tras pintar.
  - Cableado: el orden de la espera en widgets y Spotlight, que el Panel marque una sola vez y que las tarjetas no
    detecten en el acto.
  - Mutantes: quitar la espera de los widgets cae. Cambiar `>` por `>=` en el desempate de `match` sobrevive, pero es
    equivalente: no hay claves repetidas entre marcas.

## Medido en el iPhone 14 (5-dic-2026)

Yala Dev `Release-Dev` con `DEBUG`, compilada en una copia de perfilado, con 3.100 registros de
`-uitest -uitest-seed-volumen`. «Antes» es `origin/2.3.1` y «después», este PR. Método:

- **Arranque**: xctrace Time Profiler en frío (`--launch`), 30 s, y la marca `PERF arranque` de la consola en otros
  dos arranques.
- **Pagos**: Time Profiler desde el lanzamiento, 45 s. A los ~22 s, Más → Pagos planificados con Device MCP. Las
  funciones de cada bloqueo dicen cuál es la entrada en Pagos y cuál el cambio a Más. La build no admite depurador, así
  que xctrace no puede engancharse a la app ya abierta.

| | Antes | Después |
|---|---|---|
| Panel con cifras (`PERF arranque`) | 2.529 / 2.463 ms | 2.288 / 2.231 ms |
| Arranque: bloqueos de más de 250 ms | 0 | 0 |
| Entrar en Pagos planificados: bloqueo | 708 / 694 ms | 490 / 520 ms |
| Detección de pagos que se repiten y marcas | ~200 ms dentro del bloqueo | 80-83 ms, un cuadro después |
| Cambiar a la pestaña Más | 322 / 316 ms | 343 / 318 ms |

**Orden en el hilo principal (traza 2 del arranque):**

- **Antes**: la foto de los widgets empezaba a mitad de la primera pasada del Panel (3,28 s; la pasada acababa a las 3,85 s).
- **Después**: la foto empieza a las 3,82 s, justo al acabar la pasada (3,79 s).
- **Spotlight**: en las dos builds empieza tras la pasada (3,96 s), antes por su retraso fijo y ahora por la puerta.

**El esqueleto de 20 s** (card `tablero-al-entrar-el-panel-se-queda-20-s-en-el-e-vdjy`) no se reproduce.

- En el simulador, en Debug, el Panel sale con cifras en 3,85-4,34 s con los argumentos de aquel día (`-uitest
  -uitest-seed minimal -uitest-seed-foreign-account USD`, sin reset), en 3,79-4,50 s sin semilla y en 5,49 s con reset.
- En el iPhone 14 tarda ~2,3 s con 3.100 registros.
- Los 20 s eran de la semilla que se resembraba en cada arranque. Hoy no se resiembra (`UITestSeedRelaunch`).

**Sentry en reposo** (Panel quieto en el simulador, DSN falso local, dos vueltas por lado):

- Con el seguimiento de cuelgues: ~25 despertares/s y 0,9-1 % de CPU.
- Sin él: menos de 1/s y 0 %.
- En iOS, Sentry 9.31 usa siempre `SentryANRTrackerV2`, que cuelga del `CADisplayLink` de los fotogramas;
  `pauseAppHangTracking` solo silencia los avisos.
- Jürgen: «Dejarlo encendido».

## Encontrado (fuera de lo pedido)

- **Entrar en Planificación también monta Presupuestos.** `BudgetsListView` calcula sus datos en el `body`
  (`BudgetsViewModel.calculateBudgetData`, ~100 ms) dentro del bloqueo de entrar en Pagos planificados. El resto,
  ~350 ms, es maquetado de SwiftUI de la página (pilas y marcos flexibles). Las vistas de Planificación están en el
  `toca:` del encargo 01.
- **Cambiar a la pestaña Más congela ~320 ms**, igual antes y después. Sin perseguir.
- **El Panel calcula dos veces al arrancar**: la segunda pasada (~0,7 s de hilo) coincide con la foto de los widgets y
  con Spotlight. La primera (~0,8 s de hilo, en tramos repartidos en 1,3 s) es la que deja la meta de 2 s sin cumplir.
  No se miró por qué hay segunda pasada.
- **`CalendarioPagosOpcionAUITests` en rojo desde el día 5 del mes**, también sobre `origin/2.3.1` limpio: no lo trae
  este cambio. Ticket `tickets/backlog/calendario-pagos-capsula-vencido-rojo-dia-5.md`.
