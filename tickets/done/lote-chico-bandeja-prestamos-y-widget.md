---
id: lote-chico-bandeja-prestamos-y-widget
status: done
priority: low
area: "bandeja, avisos, prestamos, widgets"
card: "YAL-722, YAL-127, YAL-703"
created: 2026-12-25
updated: 2026-12-25
source: "lote chico de 2.4 aprobado por Jürgen el 25-dic-2026"
---

# Lote chico: «Separar» con la fecha exacta, acciones del recordatorio de préstamo y «≈» en los widgets

## Qué cambia para la persona

- **«Separar» en la Bandeja (YAL-722).** Al resolver el gasto separado, su aviso y su tarjeta en vivo se van. Antes, en
  cerca de la mitad de los casos se quedaban. La tarjeta gemela también reconoce que su gasto ya está unido.
- **Recordatorio de un préstamo (YAL-127).** El aviso trae «Mandarle recordatorio» y «Mover fecha» mientras te lo deban.
- **«≈» en los widgets (YAL-703).** «Otros» de «En qué gastas» lleva la marca si lo que junta es aproximado. El total de
  cada círculo se mide contra la cifra que enseña: con una devolución grande, la duda pesa más. Los widgets de Presupuestos
  marcan lo que queda, lo gastado y el límite, como el Panel.

## Lo que conviene saber

- Los campos nuevos de la foto son opcionales en los dos lados. Con una foto vieja, el total usa la marca de antes, y
  «Otros» y Presupuestos van sin ella.
- Las filas de subcategoría siguen sin «≈», como en la app.
- Pruebas: `YalaTests/LoteChicoBandejaPrestamosWidget/` y `YalaUITests/LoteChicoBandejaPrestamosWidget/`.
- Pendiente de un iPhone: el recordatorio de préstamo que manda iOS y un presupuesto con un gasto en otra divisa.
