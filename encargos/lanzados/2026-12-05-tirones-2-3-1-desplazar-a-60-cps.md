Yala
# Tirones 2.3.1 · 4 — Desplazar a 60 cps: vidrio y geometría por cuadro
---
esfuerzo: high
cierre: cierra-sola
card: tablero-tirones-2-3-1-4-desplazar-a-60-cps-vidri-ru43
depende: #1334
toca: Yala/App/Views/Shared/WidgetHelpCircleLabel.swift, Yala/App/Views/Shared/InfoHintButton.swift, Yala/App/Views/Shared/HeroHeader.swift, Yala/App/Views/Panel/InfoSheets/WidgetInfoButton.swift, Yala/App/Views/Panel/HeroMonthView.swift, Yala/App/Views/Shared/ToolbarVerticalBar.swift, Yala/App/Views/Shared/PairedColumnsLayout.swift, Yala/App/Views/Panel/TrendChartView.swift, Yala/App/Views/Panel/Components/TodayHintGlassPill.swift, docs/rendimiento-2-3-1/
---

Cuarta sesión de la serie de tirones de 2.3.1. Informe y trazas: `docs/rendimiento-2-3-1/README.md` (causa 3).

El informe y este encargo viven en `docs/rendimiento-2-3-1/` desde el PR de la sesión de tirones (https://github.com/jur211296/Yala/pull/1334); si aún no está en `origin/2.3.1`, léelos en esa rama.

## Medición que lo justifica

Con la cuenta real, desplazar el Panel da 37-40 cps (meta 60). En Yala Dev (Release, 3.100 registros) 45-59 cps con el
hilo principal al 35-40 % mientras se desplaza. El instrumento de SwiftUI cuenta ~67.000 actualizaciones por segundo:
casi todas de Liquid Glass (`GlassEntryLayout`, `GlassEffectLayout`, `GlassContainerResolver`: ~50 por cuadro) y de
`GeometryReader` (~50 por cuadro); los `body` de Yala pesan 21 ms en 5,5 s. El primero con nombre es el «?» de cada
widget (`WidgetHelpCircleLabel`, vidrio interactivo), dentro de `VerticalFoldReader` y `StaysOutOfVerticalBar`.
Quitar solo el `.interactive()` NO cambió los cps (medido): hay que ir a por el conjunto.

## Qué se pide

1. Inventario medido: qué piezas con vidrio o `GeometryReader` viven DENTRO de lo que se desplaza en el Panel, y cuánto
   cuesta cada una por cuadro (instrumento de SwiftUI, por vista).
2. Lo que no cambia lo que se ve, se arregla: `GeometryReader` que mide cada cuadro sin necesidad (lectores del pliegue
   del Duo en el iPhone, que no tiene pliegue), vidrios agrupados en un `GlassEffectContainer` donde ya van juntos.
3. Lo que cambia lo que se ve (el vidrio del «?» y de las píldoras dentro del contenido que se desplaza), **es decisión
   de Jürgen**: propuesta visual con capturas antes/después y la medición de cada opción (su criterio: «el vidrio se
   queda, se jerarquiza con rellenos sólidos»). Sin su elección, no se cambia.
4. Antes y después en el iPhone 14 (Release, `-uitest -uitest-seed-volumen`).

## Meta

Desplazar el Panel, Registros y Estadísticas a ≥ 58 cps sostenidos en el iPhone 14, sin cuadros perdidos seguidos.

## No tocar

La barra de pestañas, la barra superior ni el «+» flotante del sistema. Sin firma de IA.
## Paso 0 — decisiones

> Modo semi. Resueltas por la sesión con su recomendación (lo menor y reversible); lo que cambia lo que se ve queda
> para Jürgen, como pide el encargo. Se discuten en el PR.

**D1 · ¿Dónde se mide el inventario por vista?** → En el iPhone 14 (Release-Dev + `DEBUG` temporal solo en el target
Yala, semilla `-uitest -uitest-seed-volumen`). Por qué: el instrumento SwiftUI no registra nada en el simulador (medido:
tablas vacías adjuntando y lanzando). Alternativa descartada: simulador, sin datos.

**D2 · ¿Cómo se apagan los lectores de geometría del Duo en el iPhone sin romper el Duo?** → El lector que mide en
`.global` pasa a un `.background { if <hay pliegue / hay barra vertical> { Color.clear.onGeometryChange… } }`. Por
qué: sin pliegue ni barra no hay nada que traducir, y en un fondo el contenido no cambia de identidad al plegar.
Alternativa descartada: `if` sobre el contenido (rehace el scroll y pierde la posición al plegar).

**D3 · ¿La máscara del fundido de carruseles (`fadesTowardVerticalBar`) se quita en el iPhone?** → Solo si la medición
dice que pesa; quitarla exige rama estructural y al plegar el Duo el carrusel volvería al principio. Por qué: el
encargo pide arreglar sin cambiar lo que se ve, y eso incluye el Duo.

**D4 · ¿Agrupar vidrios en `GlassEffectContainer`?** → Solo donde ya van juntos y no cambian de ancho (los dos
círculos de la cabecera de sección). Los chips de cuenta no: la regla de `swiftui-ds.md` dice que un contenedor
alrededor de chips que cambian de ancho rompe la animación.

**D5 · ¿Qué hago con el vidrio del «?» y de las píldoras dentro del scroll?** → Propuesta visual con capturas y
medición por opción, en un artifact, y pregunta a Jürgen. Sin su elección no se cambia (lo dice el encargo).

**D6 · Turno del iPhone 14 con la sesión de la Mini (ciclo de la nube).** → Se espera a su candado; la medición de
la Max va cuando lo suelte. A las ~07:14 se instaló por error un Yala Dev de esta sesión sin ver su candado; avisado
por `turno_merge avisar`.

**D7 · Cambio temporal del `.pbxproj` (`DEBUG` en Release-Dev)** → Solo para medir; no se commitea (se revierte
antes del gate).
