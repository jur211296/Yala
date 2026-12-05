---
id: 2026-12-05-uitest-panel-header-tus-finanzas-rojo-en-2-3-1
status: backlog
priority: medium
area: "panel, tests, adaptive"
created: 2026-12-05
updated: 2026-12-05
owner: frank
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
