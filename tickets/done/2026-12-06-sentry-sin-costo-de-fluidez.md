---
id: 2026-12-06-sentry-sin-costo-de-fluidez
status: done
priority: high
area: stability
created: 2026-12-06
updated: 2026-12-06
card: tablero-sentry-sin-costo-de-fluidez-apagar-el-re-vx16
source: "Decisión de Jürgen, 6-dic 14:13 Lima: «Prefiero que la aplicación fluya bien a tener un análisis de errores tan intenso si afecta negativamente.»"
---

# Sentry sin costo de fluidez

Sentry ya no vigila cada toque ni cada fotograma de la app. Sigue avisando de cada caída, con el mismo filtro de datos
personales y el mismo id anónimo.

## Qué cambia para quien usa Yala

- Con la app quieta en el Panel, la configuración de TestFlight y la App Store despertaba al teléfono unas 60-70 veces
  por segundo solo por Sentry. Ahora, entre 0,7 y 1,4 veces por segundo.
- Al cambiar de pestaña, Sentry ya no aparece en el hilo principal.
- Se pierden dos avisos: los cuelgues de más de 2 s y los cierres del sistema por memoria o por vigilancia
  (WatchdogTermination, el aviso YALA-IOS-B). Las caídas siguen llegando todas.

## Opción por opción

Leído en el código de sentry-cocoa 9.31.0, la versión que usa Yala.

| Opción | Antes | Ahora | Motivo |
|---|---|---|---|
| `enableSwizzling` | encendida | **apagada** | Engancha cada toque (`sendAction`), cada `viewDidAppear`, la red y NSData. Para el registro de caídas solo pesa en macOS. |
| `enableNetworkBreadcrumbs` | encendida | **apagada** | Depende del swizzle de red; sin él no registra nada y queda explícito. |
| `enableUIViewControllerTracing` | encendida | **apagada** | Engancha la aparición de cada pantalla; solo sirve para trazas, que ya estaban apagadas. |
| `enableAppHangTracking` | encendida en TestFlight y App Store | **apagada** | Un hilo que sondea el principal y un `CADisplayLink` en cada fotograma. Medido: ~60-70 despertares/s. |
| `enableWatchdogTerminationTracking` | encendida en TestFlight y App Store | **apagada** | En esta versión monta el mismo vigilante que los cuelgues (`SentryANRTrackerV2` + frames tracker). Medido solo: ~68 despertares/s. |
| `enableUserInteractionTracing` | apagada | apagada | Ya lo estaba. |
| Trazas (`tracesSampleRate = 0`, auto performance, red, IO, CoreData) | apagadas | apagadas | Ya lo estaban. |
| `enableLogs`, capturas, jerarquía de vistas, Session Replay | apagados | apagados | Ya lo estaban. |
| `enableMetricKit` | apagada (defecto) | apagada | No se añade nada que nadie pidió. Ver «Encontrado». |
| Profiling, TTFD | apagados (defecto) | apagados | Ídem. |
| Manejador de caídas (`enableCrashHandler`) y `attachStacktrace` | encendidos | encendidos | Es para lo que está Sentry. Coste cero hasta que la app cae. |
| `enableAutoSessionTracking` | encendida | encendida | Solo observadores de ciclo de vida; da la tasa de sesiones sin caídas. |
| `enableAutoBreadcrumbTracking` | encendida | encendida | Sin swizzle quedan las migas por notificación (ciclo de vida, memoria baja), sin coste por fotograma. Enciende la monitorización de batería y orientación, que no se pudo medir en el simulador. |
| `beforeSend` / `beforeBreadcrumb` (filtro de datos personales) | encendidos | encendidos | Sin cambios. |
| Id anónimo de instalación | encendido | encendido | Sin cambios. |
| MemoryDiagnostics (migas manuales) | encendido | encendido | Muestrea cada 10 s; viaja con cada caída y con el aviso de memoria baja. |
| `sendClientReports` | encendido | encendido | Informe de eventos descartados; viaja con los eventos. |

Además se retiró el gancho de desarrollo `-sentry-test-hang`, que solo servía para probar el vigilante.

## Medido

Simulador iPhone 17 Pro, iOS 27.2, build Release-Dev con un DSN falso local (no sale nada a Sentry). Reposo: 30 s con el
Panel quieto, despertares del proceso por segundo (`top`, delta de `idlew`) y CPU (`ps`). Pestañas: Time Profiler,
20 cambios Panel ↔ Estadísticas, muestras del hilo principal con un marco de Sentry en la pila.

| Configuración | Despertares/s en reposo | CPU en reposo | Hilo principal al cambiar de pestaña |
|---|---|---|---|
| Antes, TestFlight/App Store (vigilante + watchdog + swizzle) | 63,0 · 59,9 · 71,3 | 0,63-1,00 % | 344 muestras, 30 con Sentry (8,7 %), casi todas `SentryFramesTracker.displayLinkCallback` |
| Antes, desarrollo (sin vigilante, con swizzle) | 1,2 · 0,6 | 0,07 % | 26 muestras, 0 con Sentry |
| Solo WatchdogTermination encendido | 68,4 · 68,8 | 0,60-0,63 % | — |
| **Después** | **0,7 · 1,4** | **0,07 %** | **42 muestras, 0 con Sentry** |

Una lectura de la primera fila salió anómala (1,5/s) y se repitió dos veces más; no entra en la tabla.

**Límites de la medida:** el almacén estaba vacío (sin `-uitest` la app abre el de iCloud, y con `-uitest` Sentry no
arranca), así que el coste por toque del swizzle queda por debajo de la resolución de 1 ms del perfilador. Para ese
coste vale la medida del iPhone 14 del PR de los tirones (#1352, ~10 % del hilo principal en un toque).

## Pruebas

- `YalaTests/SentryFluidez/SentryFluidezTests`: siete casos sobre `ErrorReportingService.configure` en los cuatro
  entornos — sin enganches de toques, sin vigilante, el frames tracker no arranca (réplica de la regla del SDK), sin
  trazas ni profiling, el reporte de caídas sigue vivo, los eventos siguen pasando por el filtro, y el arranque usa esa
  configuración (scan sin comentarios).
- `ErrorReportContextLogicTests`: se retiró el caso del vigilante en TestFlight y App Store, que ya no existe.
- Mutante (swizzling y watchdog encendidos): la suite cae con 12 issues. Revertido.

## Encontrado

- El ticket `2026-12-06-sentry-cuenta-cierres-forzados-del-qa-en-testflight` queda sin objeto: sin WatchdogTermination,
  Sentry ya no cuenta esos cierres. No se toca desde aquí.
- MetricKit podría devolver diagnósticos de cuelgues y de memoria sin coste en la app (los entrega iOS al día
  siguiente). Queda como opción para Jürgen.
