---
id: pdf-pages-render-without-a-pixel-ceiling
status: done
priority: low
area: stability
created: 2026-11-12
updated: 2026-11-28
source: encargo 2026-11-12-memoria-produccion-yala-ios-b (review adversarial)
---

# Las páginas de un PDF se pintan sin techo de píxeles

`PDFPageImport.render` pinta cada página al doble de su `mediaBox`, sin tope. Un PDF hecho a partir de una foto, con el
`mediaBox` en píxeles (p. ej. 8064×6048 pt), se pintaría a 16128×12096: unos 780 MB por página, y hasta diez por tanda.
Inferido por lectura del código, no medido: falta comprobar qué `mediaBox` produce «Crear PDF» de Archivos con una foto.

Arreglo probable: acotar el tamaño de render al mismo lado mayor que `PhotoIntake.currentIntakeMaxEdge()`. Con test de
memoria pintada como `PhotoIntakeTests.paintedPhotosStaySmall`.

## Hecho (2026-11-28, lote 4 de 2.3)

**Medido:** un PDF hecho de una foto de 48 MP (`PDFPage(image:)` con una foto de 8064 × 6048 px) trae un mediaBox de
**8064 × 6048 puntos**. Sin techo se pintaba a 16128 × 12096 px: unos 780 MB por página en memoria.

**Arreglo:** `PDFPageImport.render` pinta a 2× sin pasar del lado mayor con que entra una foto
(`PhotoIntake.currentIntakeMaxEdge()`, de 2048 a 4096 px), como proponía este ticket. Una página A4 sigue a 2× (1190 × 1684).
De paso se midió que `PDFPage.thumbnail(of:)` pinta a escala 1: el tamaño pedido son los píxeles que salen.

**Pruebas:** `YalaTests/Finde23GruposYMonitoreo/PDFPageCeilingTests` (la medida del mediaBox, el techo con 2048 y 4096, el
camino entero de `open`, la A4 y la cuenta pura).
