---
id: 2026-12-02-analisis-flotante-vs-botones-hero
status: backlog
priority: medium
area: "performance, panel, records, statistics, fab"
created: 2026-12-02
updated: 2026-12-02
source: "encargo de Jürgen del 2-dic-2026 («Medir si el flotante que aparece al bajar frena el scroll…», solo informe)"
---
# ¿Frena el scroll el flotante? A (botones bajo el hero) vs B (flotante siempre): medido en el iPhone 14

Jürgen nota demora al bajar y sospecha del «+» flotante que aparece al hacer scroll. Análisis A contra B en el iPhone 14
real con 16 k movimientos, sin cambios en la app. Espera su decisión (A, B u otra) para 2.4.

## Hecho cuando

- Mapa de pantallas con fila o píldora bajo el hero y flotante, y qué cambia en B.
- A contra B medido en el iPhone 14 (no simulador) en cuatro escenarios, con repeticiones y ruido separado.
- Respuesta con dato: ¿es el flotante o es otra cosa?
- Experiencia: qué tapa, pulgar, toques, girado; con capturas reales.
- Recomendación con costo y alcance para card de 2.4, sin crearla.

## Resolución (2026-12-02)

Informe: `docs/analisis/flotante-vs-botones-hero/README.md` (método, datos crudos en `datos/`, scripts para repetirlo).

- **No es el flotante lo que frena.** La primera entrada a Estadísticas › Resumen bloquea 4,5 s (la nota de salud
  recorre los 16 k por presupuesto; Estadísticas no usa el índice por fechas que el Panel ya usa) y cada entrada a
  Registros cuesta ~0,4 s («Tu dinero hoy» sin memoria). Pasa igual en A y en B.
- **El flotante cuesta poco y se puede quitar:** ~1 fotograma cada vez que entra o sale en Panel y Presupuestos, y un
  tirón de 117–133 ms en Registros porque su estado repinta la vista entera, que llama a `computeTransactionDateRange`
  dentro del `body`.
- **Recomendación: A** + card de 2.4 con tres arreglos S (índice en la nota de Estadísticas, memoria de «Tu dinero hoy»
  en Registros, sacar `computeTransactionDateRange` del `body` de Registros). B tapa importes desde que entras, añade un
  toque para registrar a mano y obliga a revisar 107 ficheros de XCUITest.

**Espera:** la decisión de Jürgen (A + card, B u otra).
