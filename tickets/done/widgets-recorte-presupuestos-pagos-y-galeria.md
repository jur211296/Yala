---
id: widgets-recorte-presupuestos-pagos-y-galeria
status: done
priority: medium
area: widgets
created: 2026-12-22
updated: 2026-12-22
card: YAL-693
source: "encargo 2026-12-22-widgets-recorte-presupuestos-pagos-y-galeria (nació de la auditoría de widgets, YAL-680)"
---

# Presupuestos y Pagos planificados en pequeño, y la galería de inicio en 8

Última pieza del recorte: los dos widgets que faltaban en pequeño y el orden final de la galería.

## Qué cambió

- **Presupuestos pequeño**: un presupuesto, con lo que te queda (o por cuánto te pasaste), su barra con la marca de ritmo y
  «S/ 503 de S/ 600». Enseña el que eliges al editar el widget; si no eliges, el que va más justo.
- **Pagos planificados pequeño**: el próximo pago, con su importe y cuándo vence. También se puede elegir. Uno que ya
  marcaste con «Ya lo pagué» en otro widget deja su sitio al siguiente. Tocarlo abre Pagos planificados; el botón «Ya lo
  pagué» sigue en los tamaños con lista.
- **La galería de inicio ofrece ocho widgets, 19 páginas**: Registrar, Saldo, Presupuestos, Gastos, En qué gastas, Pagos
  planificados, Grupos y Resumen del mes. Los retirados siguen vivos para quien los tiene puestos.
- **Los ejemplos de la galería cuadran entre sí**: el mismo saldo, gasto, ingresos, neto y categorías en todos, y cada
  presupuesto ha gastado lo que «En qué gastas» dice de su categoría.
- **La ayuda sobre los widgets** nombraba «últimos registros»; ahora nombra los que hay, en los 16 idiomas.
- La pantalla bloqueada no cambia: los mismos cuatro widgets, iguales al píxel.

## Cómo se comprobó

`YalaTests/WidgetPresupuestosYPagos/` fija los ocho widgets, su orden y sus tamaños, los cuatro de la pantalla bloqueada, los
nombres en los 16 idiomas y las cifras de ejemplo. Capturas con una copia del banco `qa/widget-render/`: claro, oscuro,
tintado, StandBy, iPhone SE, vacío, presupuesto pasado, pago vencido y ojo cerrado.
