---
id: 2026-12-06-sentry-cuenta-cierres-forzados-del-qa-en-testflight
status: done
priority: low
area: "stability, telemetry"
created: 2026-12-06
updated: 2026-12-07
card: tablero-sentry-cuenta-como-cierre-por-memoria-lo-ug54
source: "lote de estabilidad 2.3.1, punto 1 (docs/qa/estabilidad-2-3-1/cierre-por-memoria-panel.md)"
---

# Sentry cuenta como cierre por memoria los cierres forzados del QA en TestFlight

## Qué pasa

Sentry da por «el sistema la mató por memoria» (WatchdogTermination) cualquier cierre de Yala en primer plano sin crash.
En noviembre se apagó ese aviso en las builds de desarrollo (`ErrorReportContextLogic.tracksHangsAndWatchdog`), pero sigue
encendido en TestFlight, a propósito, porque ahí están los testers. Cuando el QA mide una build de TestFlight en el iPhone 14
y cierra Yala a la fuerza para arrancar en frío (Device MCP `terminate_app`, `devicectl … SIGKILL`), cada cierre suma un
evento a YALA-IOS-B. El 6-dic fueron los 7 eventos de 2.3.1, todos de la verificación de tirones, y costaron un lote de
investigación.

## Opciones (sin decidir)

- Etiquetar en Sentry las sesiones del iPhone de QA y filtrarlas del issue.
- Una regla de filtrado en el proyecto de Sentry para ese aparato.
- Aceptar el ruido y cruzar cada pico con los cierres de las sesiones de QA antes de abrir trabajo, como se hizo aquí.

## Cierre (7-dic-2026, lote «CI y registro de 2.3.1»)

Resuelto sin código nuevo. El PR «Sentry sin costo de fluidez» (mergeado el 6-dic, 17:30) apagó
`enableWatchdogTerminationTracking` en todas las builds, y la build 4 de 2.3.1 en TestFlight ya lo lleva: un cierre
forzado del QA ya no llega como WatchdogTermination, porque ningún cierre lo hace. Los 7 eventos eran de la build 2.
Lo fija `SentryFluidezTests`. Cómo leerlo en cada barrido: `docs/ci-y-registro-2-3-1/informe.md`, punto 4.
