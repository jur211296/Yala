---
id: 2026-12-30-devoluciones-e-bandeja-iphone
status: done
priority: high
area: "inbox-crud"
created: 2026-12-30
updated: 2027-01-01
source: Pieza 7 de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Marcar devoluciones al revisar ingresos de la Bandeja en el iPhone

Sesión 9 de 15 de la cadena de devoluciones (YAL-926).

## Cómo funciona

Al revisar un ingreso de la Bandeja, «Categoría» lleva al pie «Devolución de un gasto registrado», con el mismo buscador y
la misma tarjeta que Nuevo registro. «Guardar» deja el ingreso en la cuenta donde llegó, unido a su gasto.

Con «Dejar para después», la Bandeja dice «Devolución de gasto • Cena con amigos» y el gasto sigue elegido al reabrir.

La Bandeja no pregunta ni detecta nada. «Guardar los listos» y deslizar no unen nada: dejan pendiente el ingreso con gasto
elegido, para guardarlo abierto.

## Resolución

- El gasto elegido se apunta en este iPhone (`BandejaDevolucionMarca`), sin campo nuevo ni SQL. En otro teléfono el
  ingreso llega sin categoría y la pide.
- `DraftService.approveDraftAsRefund`: el ingreso, su unión y el borrador van en un solo guardado.
- Pruebas: `YalaTests/DevolucionesEBandeja/` y `YalaUITests/DevolucionesEBandeja/`.
