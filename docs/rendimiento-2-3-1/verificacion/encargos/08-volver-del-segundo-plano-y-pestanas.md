Yala
# Tirones 2.3.1 · 10 — Volver del segundo plano y cambiar de pestaña: lo que queda
---
esfuerzo: medium
cierre: cierra-sola
toca: Yala/Services/Spotlight/SpotlightIndexService.swift, Yala/App/Views/Panel/Sections/PanelHeroSection.swift, Yala/App/ViewModels/PanelViewModel.swift, Yala/Services/ErrorReporting/, YalaTests/, docs/rendimiento-2-3-1/
---

Sale de la verificación de los tirones en TestFlight (`docs/rendimiento-2-3-1/verificacion/README.md`, 6-dic-2026).

## Medición que lo justifica

- **Volver del segundo plano**: 4-7 congelamientos > 100 ms en los 3 s siguientes (peor 554-638 ms), como en la build 1
  (2-7, peor 679-1.552 ms). En la pila: `SpotlightIndexService.readSlice` en el hilo principal (85 muestras: el `fetch`
  de cada tanda con `relationshipKeyPathsForPrefetching`), el recálculo del Panel (encargo 8) y los textos de la
  comparativa (`ComparisonPhraseLogic.rangeText`, `ComparativeLabelsLogic.name`, ~80 muestras).
- **Cambiar Panel ↔ Registros**: los seis cambios congelan 118-208 ms (antes ~230 ms). En la pila: el `body` de SwiftUI
  sin símbolos, `PanelHeroSection.computeMoney` dentro del `body` (36 muestras) y el envío de eventos de UIKit pasando
  por el swizzle de Sentry (`SentrySwizzleWrapperHelper swizzleSendEvent`, 49-77 muestras por cambio).
- **Reposo**: 124 despertares por segundo con la app quieta, igual que en la build 1 (el `CADisplayLink` del
  seguimiento de cuelgues de Sentry, ya señalado en el encargo 5).

## Qué se pide

1. Spotlight: leer las tandas fuera del hilo principal (contexto propio en segundo plano) o diferir la reindexación al
   volver hasta que la pantalla esté quieta.
2. Sacar `computeMoney` del `body` del héroe del Panel (cachearlo en el modelo con la versión de datos).
3. Medir cuánto cuesta el swizzle de eventos de Sentry y el seguimiento de cuelgues (con y sin, en el iPhone 14) y
   proponer a Jürgen apagarlos o muestrearlos: es una decisión de producto sobre qué se pierde de diagnóstico.
4. Repetir los tramos `pestanas` y `segundo-plano` y el reposo con `scripts/medir.sh`.
