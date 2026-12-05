Yala
# Tirones 2.3.1 · 5 — Arranque, Pagos planificados y el esqueleto de 20 s
---
esfuerzo: high
cierre: cierra-sola
toca: Yala/Services/Spotlight/, Yala/Services/WidgetDataCache.swift, Yala/App/Logic/FotoWidgetsArranque/, Yala/App/ViewModels/PanelViewModel.swift, Yala/App/Views/Planning/PagosRecurrentes/, Yala/App/Logic/PagosRecurrentes/, Yala/App/Logic/SubscriptionBrandCatalog.swift, Yala/Services/ErrorReporting/ErrorReportingService.swift, docs/rendimiento-2-3-1/
---

Quinta sesión de la serie de tirones de 2.3.1. Informe y trazas: `docs/rendimiento-2-3-1/README.md` (causas 2, 4 y 5).
La lógica de pagos recurrentes (`Yala/App/Logic/PagosRecurrentes/`) la comparten Pagos planificados y la Bandeja: si el cambio la toca, corre sus pruebas.

## Medición que lo justifica

- **Arranque en frío** con la cuenta real: hilo principal al ~90 % durante 5 s y un congelamiento de 946 ms a los 18 s.
  Lo caro: recálculo del Panel 1,2 s, Spotlight 627 ms (`SpotlightIndexService.desiredEntries`), foto de los widgets
  619 ms (`WidgetDataCache.rebuildPendingInStages`), proyección 455 ms.
- **Pagos planificados**: entrar congela 902 ms; `RecurringChangesCards.refreshIfNeeded` detecta cambios de suscripciones
  buscando marcas por nombre (`SubscriptionBrandCatalog.match`, 231 ms) en el hilo principal.
- **La card «Al entrar, el Panel se queda ~20 s en el esqueleto (iPhone 14)»** no se reprodujo el 5-dic (el Panel salió
  con cifras en ≤ 3 s en un arranque en frío con la cuenta real). Hay que reproducirla antes de tocar nada: con qué
  estado del almacén y de la nube pasa.
- **Reposo**: 124 despertares por segundo con la app quieta; parte es el `CADisplayLink` del seguimiento de cuelgues de
  Sentry (`enableAppHangTracking`).

## Qué se pide

1. Spotlight y la foto de los widgets del arranque, fuera del hilo principal o por tramos que cedan, y después de que el
   Panel enseñe sus cifras.
2. Las marcas de suscripciones: índice armado una vez (no un recorrido del catálogo por cobro) y la detección fuera del
   `body`/`onAppear` síncrono.
3. Reproducir la card del esqueleto de 20 s; si es la misma causa, arreglarla aquí; si no, dejarla con su diagnóstico.
4. **Pregunta para Jürgen**, no se decide sola: ¿apagar el seguimiento de cuelgues de Sentry a cambio de menos
   despertares en reposo? Con la medición de los dos lados.
5. Antes y después en el iPhone 14 (Release, `-uitest -uitest-seed-volumen`).

## Meta

Arranque en frío sin congelamientos de más de 250 ms y con el Panel con cifras en ≤ 2 s; entrar en Pagos planificados
sin congelamientos de más de 250 ms.

## No tocar

El esquema de iCloud ni el modelo de datos. Sin firma de IA.

## Resultado (5-dic-2026, sesión de la Mini)

Hechos los cinco puntos. La meta se cumple en el arranque (ningún congelamiento de más de 250 ms), pero no en las otras
dos cifras: el Panel tarda ~2,25 s en enseñar sus cifras (meta: 2 s), y entrar en Pagos planificados aún congela
~500 ms (meta: 250 ms). Lo que queda ya no es de este encargo: está en «Encontrado».

**Medido en el iPhone 14**: Yala Dev `Release-Dev` con `DEBUG` (copia de perfilado), 3.100 registros sembrados con
`-uitest -uitest-seed-volumen`. «Antes» es `origin/2.3.1` y «después», este PR. Se midió con xctrace Time Profiler (tabla de
bloqueos de más de 250 ms) y con la marca `PERF arranque` de la consola. Dos vueltas por lado:

| | Antes | Después |
|---|---|---|
| Arranque en frío: Panel con cifras (`PERF arranque`) | 2.529 / 2.463 ms | 2.288 / 2.231 ms |
| Arranque en frío: bloqueos de más de 250 ms | 0 | 0 |
| Entrar en Pagos planificados: bloqueo | 708 / 694 ms | 490 / 520 ms |
| …de ello, detectar pagos que se repiten y buscar marcas | ~200 ms dentro del bloqueo | ~80 ms, un cuadro después, fuera del bloqueo |

- **Arranque.** El Panel calcula dos veces al arrancar. Antes, la foto de los widgets empezaba a mitad de la primera
  pasada. Ahora espera a que esa pasada termine (`PanelConCifras`). Spotlight ya caía detrás por su retraso fijo, y
  ahora lo garantiza la misma puerta. La segunda pasada del Panel sigue coincidiendo con los dos.
- **Pagos planificados.** La búsqueda de marcas pasa de recorrer el catálogo con expresiones regulares por cada cobro
  a un índice que se arma una vez. Tiene el mismo resultado para todo el catálogo (test de paridad). Además, la detección
  corre un cuadro después de pintar (`RefrescoTrasPintar`).
- **El esqueleto de 20 s** no se reproduce. En el simulador, el Panel sale con cifras en 3,8-4,5 s con los argumentos de
  aquel día y sin ellos. En el iPhone 14 tarda ~2,3 s con 3.100 registros sembrados. La card ya anotaba 1,5 s en staging
  y hasta 3 s con la cuenta real. Los 20 s eran de la semilla que
  se resembraba en cada arranque, y hoy ya no se resiembra (`UITestSeedRelaunch`). Diagnóstico en la card; se cierra
  sin código.
- **Sentry.** En reposo, con el Panel quieto en el simulador: con el seguimiento de cuelgues, ~25 despertares/s y ~1 % de
  CPU; sin él, menos de 1/s y 0 %. Jürgen decidió dejarlo encendido.

Detalle y método: `tickets/done/2026-12-05-tirones-2-3-1-arranque-y-pagos.md`.
