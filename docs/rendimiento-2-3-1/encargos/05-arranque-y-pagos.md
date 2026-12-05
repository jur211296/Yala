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
