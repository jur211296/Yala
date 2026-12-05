Yala
# Tirones 2.3.1 · 5 — Arranque, Pagos planificados y el esqueleto de 20 s
---
esfuerzo: high
cierre: cierra-sola
card: tablero-tirones-2-3-1-5-arranque-pagos-planifica-23dw
depende: #1334
toca: Yala/Services/Spotlight/, Yala/Services/WidgetDataCache.swift, Yala/App/Logic/FotoWidgetsArranque/, Yala/App/ViewModels/PanelViewModel.swift, Yala/App/Views/Planning/PagosRecurrentes/, Yala/App/Logic/PagosRecurrentes/, Yala/App/Logic/SubscriptionBrandCatalog.swift, Yala/Services/ErrorReporting/ErrorReportingService.swift, docs/rendimiento-2-3-1/
---

Quinta sesión de la serie de tirones de 2.3.1. Informe y trazas: `docs/rendimiento-2-3-1/README.md` (causas 2, 4 y 5).
La lógica de pagos recurrentes (`Yala/App/Logic/PagosRecurrentes/`) la comparten Pagos planificados y la Bandeja: si el cambio la toca, corre sus pruebas.

El informe y este encargo viven en `docs/rendimiento-2-3-1/` desde el PR de la sesión de tirones (https://github.com/jur211296/Yala/pull/1334); si aún no está en `origin/2.3.1`, léelos en esa rama.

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
## Paso 0 — decisiones

> Resueltas en autónomo (sesión semi, decisiones técnicas): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Spotlight y la foto de widgets, a un hilo de fondo o por tramos?** → Por tramos en el hilo principal (ya lo
hacen) y **esperando a que el Panel enseñe sus cifras** (con techo, por si el Panel no se monta: shell de solo grupos,
bienvenida). Por qué: los `@Model` son `@MainActor` en este proyecto (aislamiento por defecto) y ningún sitio lee
SwiftData fuera del hilo principal; abrir ese camino para esto mete riesgo de cambio de almacén y avisos del compilador.
Alternativa descartada: `@ModelActor` en segundo plano (más ganancia teórica, sin precedente ni medida en el repo).

**D2 · ¿Cómo sabe el arranque que el Panel ya pintó?** → Una marca de proceso que el Panel pone al terminar su primer
cálculo (`finishRecalculation`), en `Logic/FotoWidgetsArranque/PanelConCifras.swift`, con techo de 6 s contado desde la
primera espera (llega en el paso 9 del arranque): una petición posterior al techo no espera. *Corregido al implementar:*
el borrador decía «al publicar su primer saldo» y «techo desde el arranque»; el final del cálculo es el punto único que
pasa siempre, y el proceso no guarda su hora de inicio. Alternativa descartada: un retraso fijo (no sabe si el Panel terminó).

**D3 · Marcas de suscripción** → Alias normalizados una vez (índice estático), mismo orden y misma regla de desempate
(resultado idéntico, fijado con test de paridad contra el algoritmo viejo), y la detección de S1 y S2 corre una vuelta
después de pintar (`RefrescoTrasPintar`, contexto atado a la generación del almacén). Por qué: el coste era normalizar
~100 alias con regex por cada cobro; en el hilo principal porque lee `@Model` (D1).

**D4 · La card del esqueleto de 20 s** → Se reproduce primero (simulador y, si el iPhone 14 está libre, en él) con los
argumentos que llevaba (`-uitest -uitest-seed minimal -uitest-seed-foreign-account USD` sin reset) y sin ellos. Si es la
semilla que se resiembra, no se toca código: diagnóstico en la card y se cierra.

**D5 · Sentry (seguimiento de cuelgues)** → No se decide: se mide reposo con y sin `enableAppHangTracking` y se pregunta
a Jürgen con las cifras. La sesión sigue con lo demás mientras contesta. **Jürgen (5-dic): «Dejarlo encendido».** Sin
cambio en `ErrorReportingService.swift`.

**D6 · Medición antes/después** → iPhone 14, Yala Dev Release-Dev con `DEBUG` (copia de perfilado), semilla
`-uitest -uitest-seed-volumen`, xctrace Time Profiler (arranque en frío y entrar en Pagos planificados). Si el iPhone está
ocupado por la sesión de la Max, se avanza y se mide cuando quede libre.
