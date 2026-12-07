---
id: 2026-12-05-uitest-panel-header-tus-finanzas-rojo-en-2-3-1
status: done
priority: medium
area: "panel, tests, adaptive"
created: 2026-12-05
updated: 2026-12-07
owner: frank
card: tablero-la-prueba-de-la-cabecera-del-panel-busca-ks7n
source: "gate del encargo «Tirones 2.3.1 · 1 — cascada de recálculos» (5-dic-2026)"
---

# `AdaptiveNavigationUITests.test_panelHeader_putsYourFinancesBesideTheBalance_inWideWindow` en rojo en 2.3.1

Medido el 5-dic-2026 en la Max (iPhone 17 Pro, iOS 27.2, scheme Yala Dev), dos veces: en el árbol del encargo de la
cascada de recálculos y en `origin/2.3.1` sin sus cambios (`e3b9b9fa9`, con el PR de páginas ocultas dentro). Falla
igual en las dos, así que no lo trae ese encargo:

    AdaptiveNavigationUITests.swift:459: XCTAssertGreaterThan failed: ("233.33333333333334") is not greater than
    ("784.0") - En iPhone «Tus finanzas» dejó de ir debajo.

La parte del iPhone del caso compara la `y` de «Tus finanzas» (233) con la del saldo (784): el saldo sale muy por debajo
de su sitio. Candidatos sin medir: el esqueleto del Panel del lote nocturno A (el saldo todavía en esqueleto o en otra
posición al leer) o el aviso del Panel de los lotes del 4-5 dic.

## Hecho cuando

El caso pasa en el simulador sobre `2.3.1`, o el test se corrige si lo que cambió es el diseño y no un bug, con la
causa escrita aquí.

## Causa (medida el 7-dic-2026)

Es la prueba, no el Panel. `fab_new_transaction` ya no es una fila de acciones de la cabecera: desde «un solo «+» en Panel,
Registros y Estadísticas» (lote L01, 2-dic-2026) es el «+» flotante de `FABStackView`, abajo a la derecha. Su `maxY`
(784) es el del «+» flotante, y «Tus finanzas» (233) queda por encima. La comparación que quería la prueba (cabecera:
saldo y acciones; «Tus finanzas» debajo en iPhone y al lado en ancho) se hace hoy contra el saldo (`panel_hero_figure`
de `PanelHeroSection`, columna `.leading` de `HeaderBandLayout`).

Sigue roja en la corrida del 7-dic (run 47738920222, tanda 5, 3 de 3). `AdaptiveNavigationUITests.swift` queda fuera del
alcance del lote de rojos de 2.3.1: el caso va a `qa/cuarentena.json` con este ticket hasta el arreglo.

## Arreglo (lote «cierre de sesión y pruebas» de 2.3.1, 7-dic-2026)

La prueba compara «Tus finanzas» con el saldo (`panel_hero_figure`): debajo en iPhone, a su derecha y en su banda en
ancho. Pasa 2 de 2 en la Max (iPhone 17 Pro, iOS 27.2) y sale de `qa/cuarentena.json`. El Panel no se tocó.
