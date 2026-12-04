---
id: 2026-11-29-calendario-pagos-planificados-opcion-a
status: done
priority: medium
area: "scheduled-payments, calendar, ui"
created: 2026-11-29
updated: 2026-11-29
card: tablero-elegir-propuesta-del-calendario-de-pagos-rabi
source: "decisión de Jürgen del 29-nov-2026 (opción A del diseño en docs/diseno/calendario-pagos-planificados/)"
---

# Calendario de Pagos planificados más grande: opción A

Jürgen pidió un calendario más grande: los logos no se distinguían y el monto bajo los logos se confundía con el número
del día. De las tres propuestas eligió la A.

## Qué cambia para quien usa la app

- La celda ya no enseña montos: solo el día y los logos.
- El calendario va a todo el ancho, sin la tarjeta alrededor.
- El estado se ve con forma además de color: ✓ todo pagado, ! algo vencido, sin marca si está pendiente. Lo pagado sale
  con el logo atenuado.
- Mosaico de logos: un pago a 26 pt; de 2 a 4, rejilla de 20 pt; con 5 o más, tres logos y «+N».
- El día va arriba a la izquierda; hoy, en cápsula índigo.
- Al tocar un día, la lista de debajo lleva el total de ese día en su cabecera.
- El mes, en tres cápsulas arriba: pagado, por pagar y vencido (esta, solo si hay algo vencido).
- Con texto grande la celda crece en alto y el número del día crece; el mosaico no.

## Decisiones tomadas sin preguntar

- Preguntas 2 a 4 del README: tres cápsulas y sin tarjeta, como dice la propuesta A. Los ingresos planificados siguen en
  el calendario como hoy (no cuentan en las cápsulas, igual que en la cabecera).
- La leyenda se queda, con las marcas nuevas (✓, !, ○).
- El total del día va por divisa («S/ 1,525.80 + US$ 17.99») y sin el «N pagos» de la maqueta: no hay clave de texto
  para ese contador y el encargo pedía no crear claves.

## Hecho cuando

Celda sin montos, mosaico a 26/20 pt con «+N», todo el ancho, estado sin depender del color, total del día y tres
cápsulas que suman bien, texto grande sin cortes, tests en `YalaTests/CalendarioPagosOpcionA/`.
