---
id: 2026-11-29-textos-grandes-panel-y-registro
status: done
priority: medium
area: "accesibilidad, panel, nuevo registro"
created: 2026-11-29
updated: 2026-11-29
---
# Texto grande en el Panel y Nuevo registro

Restos de texto grande de los cierres del 29-nov-2026 (pulido de 2.3, avisos y cuenta larga, texto grande en Tendencias y
Flujo de caja) y una card vieja del muro de voz. Jürgen autorizó el lote el 29-nov-2026 a las 09:53 Lima. Decisiones en
el Paso 0 del encargo.

## Medición en `origin/2.3`

Medido el 29-nov-2026 con `TextosGrandesPanelYRegistroUITests` sobre `origin/2.3` (iPhone 17 Pro y iPhone SE 3.ª gen.,
iOS 27.2):

1. **Par del Panel:** sigue. Pagos planificados tenía alto fijo (192 pt) y Presupuestos crece; con AX y AX5 los dos
   bordes no coinciden.
2. **Fila del monto con CHF:** sigue. A AccessibilityXL la cápsula «Fr. ▾» empieza en x −26 y a AX5 en x −64; el monto
   pasa el borde derecho.
3. **Chips bajo «Guardar» en el SE a AX5:** no es un fallo de la app. Con arrastres largos de un dedo el chip de fecha
   queda en y 312 y la barra empieza en 431, y tocarlo abre la fecha (medido con `axe` sobre la app base). El ticket lo
   vio con arrastres cortos de XCUITest, que no llegaban. Se cierra sin cambio; la prueba nueva fija el gesto largo.
4. **El «+» con texto grande:** ya no cae. `FormClarity23UITests#test_v3_largeText_manualEntryIsReachable` pasa en
   `origin/2.3` (25 s). Se cierra sin cambio.
5. **«22 nov» y «29 nov»:** sigue, a tamaño normal, en «Entradas y salidas» de Tendencias.
6. **Palabras con guion:** «Entretenimien-to» en la rejilla del SE a tamaño normal, sigue. «Tenden-cias» es el título
   de la guía de primera visita (`Yala/App/Views/Shared/ContextualGuideBanner.swift`), fuera del encargo: pendiente.

## Qué se hizo

- **Par del Panel:** la fila mide el alto del más alto y los dos lo llenan; Pagos planificados pasa de alto fijo a alto
  mínimo, y la pequeña de Presupuestos se topa en AX1 como su pareja (en el SE a AX5 salía «Pr e…» y «Te pa-sas por»).
- **Fila del monto:** con texto de accesibilidad el monto baja de letra hasta un 70 % para seguir junto a la cápsula; si
  haría falta más, la cápsula sube encima y el monto cabe solo en el ancho. A tamaño normal, igual.
- **Chips en el SE:** sin cambio de código (ver medición).
- **El «+»:** sin cambio (ver medición).
- **Eje de «Entradas y salidas»:** Swift Charts quita las fechas que se pisan, con prioridad para la primera y la última.
- **Palabras con guion:** grupo del Flujo con el icono encima del nombre y el nombre topado en accessibility2; selector
  de Tendencias apilado con texto de accesibilidad; rejilla de categorías con una columna menos si la palabra más larga
  no cabe.

## Pendiente

- «Tenden-cias» en la guía de primera visita de Tendencias: vive en `Yala/App/Views/Shared/ContextualGuideBanner.swift`.
- «Presu-puestos» en la cabecera de la tarjeta pequeña con texto de accesibilidad: el título lo pinta
  `PanelSmallWidgetHeader` (fuera del encargo). Antes salía «Pr e…».
