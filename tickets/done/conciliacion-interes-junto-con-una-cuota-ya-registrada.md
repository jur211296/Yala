---
id: conciliacion-interes-junto-con-una-cuota-ya-registrada
status: done
priority: low
area: "conciliador, cuotas"
created: 2026-12-23
updated: 2026-12-24
source: "revisor con checklist de YAL-715, ronda 3"
---

# Un solo «INTERESES» para varias compras cuenta dos veces si una ya está en cuotas

Hacen falta tres cosas a la vez: el banco lista cada cuota por su capital, junta el interés de todas en una fila, y una de esas
compras ya está en cuotas en Yala mientras otra falta y se registra completa.

Ejemplo inventado: «INTERESES» −80.00 = 28.26 de una compra ya registrada + 51.74 de una que falta. La fila se registra entera y
Yala apunta además los 51.74 con la compra nueva. La app no dice «cuadra»: queda a 28.26 del banco.

## Por qué

`ConciliadorMotor.sinInteresesIncluidos` solo mira las cuotas de `faltan` y `convertibles`. Le faltan las de
`cuotasRegistradas` que entraron por el capital.

## Qué haría

Contarlas también al buscar la suma, restar siempre su interés de la fila y pasar el que ya apuntó Yala de «solo en Yala» al
saldo del banco.

## Hecho

En el lote `lote-conciliacion-bandeja-post-tf` (YAL-742).
