---
id: 2026-12-05-tirones-2-3-1-7-trabas-restantes
status: done
priority: high
area: "performance, cash-flow, inbox, records, cloud-sync"
created: 2026-12-05
updated: 2026-12-05
card: tablero-tirones-2-3-1-7-flujo-de-caja-bandeja-to-dijd
source: "encargos/lanzados/2026-12-05-tirones-2-3-1-7-trabas-restantes.md (serie de tirones de 2.3.1, ADR-082)"
---

# Tirones 2.3.1 · 7 — Flujo de caja, Bandeja, volver a Registros y el ciclo de la nube

## Qué cambia para la persona

- **Entrar en Flujo de caja** ya no congela la pantalla ~0,9 s: el congelamiento más largo baja a ~0,3 s y la tabla
  aparece con las mismas cifras. Volver a Flujo de caja sin cambios pasa de ~650 ms a ~90 ms.
- **Aprobar borradores en la Bandeja** ya no hace recalcular el Panel que hay detrás en cada aprobación: el Panel
  espera a que se cierre la Bandeja y recalcula una vez.
- **Volver a Registros** sin que nada haya cambiado ya no repite la pasada de filtros (~160 ms menos).
- **Al subir muchos cambios a la nube**, cada ciclo bloquea la mitad: el drain carga solo las filas que traduce.
- «Todo el tiempo» → Panel no cambia: se midió y ya va por etapas (ver «Encontrado»).
- Sin cambios en los datos ni en lo que se ve.

## Qué se hizo

- **Flujo de caja** (`CashFlowPlanViewModel.recalcularPorTramos`): la entrada calcula la proyección en etapas que ceden
  el hilo (`CesionDelHilo`) y lee los movimientos por tramos de 400 (`movimientosPorTramos`); publica solo al final, y
  si la pantalla se va o llega otro cálculo, no publica nada (generación). La tabla lo lanza en `onAppear` y lo cancela
  en `onDisappear`; el recálculo por cambios sigue síncrono y cancela el de entrada.
- **Ampliación declarada (autorizada por el bot de Frank, opción A):** `CashFlowProjectionCalculator.calculate` recibe
  dos parámetros opcionales, `movimientosCalculados` e `historiaCalculada`. Con `nil` hace lo de siempre; el flujo de
  caja le pasa los que ya calculó por tramos. Nada más en esa carpeta.
- **La guía de 3 pasos tras crear el plan** espera a que termine el cálculo de entrada antes de decidir si sale (`CashFlowTableView`, `.task`). Sin eso, con la máquina cargada miraba antes de que hubiera proyección y no salía: lo cazó `CashFlowPlanUITests` en el gate (1 de 2 a solas antes; 3 de 3 y la clase 8/8 después).
- **Configuración del flujo de caja** (`CashFlowSetupView`): las sugerencias se generan cuando el plan ya se cargó y no
  hay plan (`.task(id: planCargado)`); antes se calculaban (~130 ms) al entrar aunque hubiera plan.
- **Bandeja — ampliación declarada (autorizada):** `PanelSheetsModifier` marca el Panel como oculto mientras la Bandeja
  está abierta (`setPageShown(false)`) y al cerrarla lo vuelve a mostrar y recarga solo si algo cambió
  (`reloadOnAppearIfStale`). Antes recargaba siempre al cerrar y, con la Bandeja abierta, cada aprobación recalculaba.
- **Volver a Registros** (`RegistrosPasadaFirma`, en `Logic/Rendimiento231/`): `RecordsViewModel` guarda la firma de la
  última pasada (datos, guardados, filtros, día) y salta la pasada si no cambió.
- **Ciclo de la nube** (`CloudSyncEngine`): el drain indexa solo las filas cuyos ids trae el History, con un `#Predicate`
  por tipo; por encima de 400 ids por tipo, la tabla entera como antes.
- **Fuera del `toca:`, decidido por mí:** `YalaTests/CloudSync/DrainUnitClockUnreadableTests.swift` busca la firma de
  `buildLookups` como literal; se actualizó a la nueva.
- Tests: `YalaTests/Rendimiento231b7/` (`FlujoEntradaPorTramosTests`, `RegistrosVolverSinRehacerTests`,
  `DrainIndexaSoloSusFilasTests`, `BandejaPanelEsperaCableadoTests`). Mutantes, todos caen: sin salto de firma, tabla
  entera siempre, ignorar la historia precalculada, sin generación.

## Medido (5-dic-2026)

iPhone 14, Yala Dev `Release-Dev` con `DEBUG` en una copia de perfilado, 3.100 registros de
`-uitest -uitest-seed-volumen`. xctrace Time Profiler desde el lanzamiento y un guion de toques por coordenadas
(sin leer la accesibilidad, que ocupa el hilo principal). «Racha» = hilo principal ocupado sin ceder ni 1,6 ms.
El ciclo de la nube se midió en el simulador (`MedicionCicloNubeTests`, 100 cambios sobre 3.100). El cierre de la
Bandeja, con la consola de la app en el iPhone: tras aprobar, ninguna línea del Panel; al cerrar,
`volver al Panel → recarga` y un solo `performCalculation`; al cerrarla otra vez sin cambios, `sin cambios, no recarga`.

| Traba | Antes | Después |
|---|---|---|
| 1 · Entrar en Flujo de caja: bloqueo (Instruments) | 865 ms | 331 ms |
| 1 · Entrar en Flujo de caja: peor racha | 689 ms | 185 ms |
| 1 · Volver a Flujo de caja | 648 ms | 93 ms |
| 2 · Aprobar con la Bandeja abierta: hilo principal / peor racha | 1,90 s / 228 ms (722 ms, el Panel de atrás) | 0,90 s / 138 ms (Panel: 0) |
| 2 · Cerrar la Bandeja: el Panel | recargaba siempre | recarga solo si algo cambió: una vez, en etapas (867 ms, tramo máx. 134 ms) |
| 3 · «Todo el tiempo» → Panel (hilo principal) | 1,45 s, peor racha 147 ms | 1,45 s, peor racha 130 ms (sin cambios) |
| 4 · Volver a Registros (hilo principal) | 462 ms, pasada de filtros 162 ms | 307 ms, pasada 0 ms |
| 5 · Ciclo de la nube: peor bloqueo (simulador) | 113-121 ms | 50-54 ms |
| 5 · Ciclo de la nube: total del ciclo | 201-287 ms | 112-152 ms |

## Encontrado (fuera del encargo)

- Entrar en Flujo de caja: la `@Query` de `FinancialReportView` reordena en memoria (~190-350 ms).
- `MonthEndBalanceLogic.compute` repite la proyección entera (~180 ms): es la peor racha que queda en Flujo de caja.
- `FuenteSaldo.saldos` cuesta ~90-100 ms dentro de cada `calculate`.
- «Todo el tiempo» en el Panel: 1,45 s de trabajo total, ya por etapas.
- Spotlight `readSlice` (140-240 ms) tras cada aprobación de la Bandeja.
- Entrar en Registros la primera vez: peor racha 140 ms.
- `FlujoCambiarLimiteUITests.test_soloEsteMes_conCero_cambiaSoloEseMes` (en cuarentena desde el 1-dic) falla también a solas, 2 de 2: en «Monto de cada mes» los borrados se pierden al reformatear el separador de miles (de «2,200» quedan «2» y luego «20»). Es la pantalla «Cálculo del monto», que este encargo no toca.

## Ticket aparte

- `tickets/backlog/2026-12-05-sesion-cerrada-tras-cerrar-a-la-fuerza.md` (traba 6, solo investigación).
