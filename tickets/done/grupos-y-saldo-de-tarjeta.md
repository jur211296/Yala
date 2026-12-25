---
id: grupos-y-saldo-de-tarjeta
status: done
priority: high
area: "scheduled-payments, inbox, groups, sync, yala-web, credit-cards, conciliador, cash-flow"
created: 2026-12-24
updated: 2026-12-24
source: "encargo 2026-12-24-grupos-y-saldo-de-tarjeta (h-513ab542b2, h-a4659544e8, h-d1c7c838b9, h-6586d2204e, h-1a83c2699a)"
card: YAL-748
---

# Pagos de grupo unidos a un cargo, repartos editados a la vez y saldo inicial con dos teléfonos

## 1. Pagos unidos a un cargo del banco

- Descartar, borrar, devolver a pendientes, aprobar o asociar un registro («Ya lo apunté») a un pago atrasado que ya se unió a un cargo usa la fecha del pago, no la del
  cargo. Antes se saltaba el mes siguiente. Vale para los de grupo y los personales.
- Guardar como gasto de grupo un pago que se unió a un cargo quita también el aviso y la tarjeta de ese cargo.
- «Listo», en el conciliador, marca con «≈» las cifras que la pantalla anterior marcaba.
- Si las ventas no se dejan leer, el Flujo de caja deja de llamar «Lo que te devuelven de una venta» a cualquier cobro. Siguen sin
  contar como ingreso hasta la siguiente lectura buena, como antes.

## 2. Dos personas editan el mismo gasto de grupo

- La web conserva la cuota de cada persona en vez de borrarla y crear otra. Necesita `webapp/supabase/web8_03_editar_gasto_conserva_cuotas.sql`
  en la base; sin ella el gateway nuevo guarda como antes.
- Al bajar una edición, la app quita las partes que dejó otra anterior. Resuelve a la vez el añadido, la web y las versiones viejas, y
  limpia los gastos que ya estaban mal cuando vuelvan a bajar.
- La última edición manda entera: si alguien añadió a Caro y otra persona cambió el reparto después sin ella, Caro sale del gasto.

## 3. Saldo inicial de una tarjeta con dos teléfonos

- Devolver una parte y editar el saldo inicial cambian su fila por otra. El guardado del otro teléfono cae sobre la vieja, así que
  no se lleva el cambio. La nueva recuerda en `metaRef` qué se devolvió y cuándo se editó. Sin campos nuevos ni registros de más.
- Si los dos editan el saldo, vale el último que se escribió; antes podían quedar dos saldos sumados.

## Lo que no cubre

- Una edición de un gasto que llegue partida entre dos páginas de 500 filas, o hecha con la hora del teléfono adelantada más de un
  minuto: ahí las partes de más se quedan hasta la edición siguiente.
- Una versión anterior de la app que sube tarde una edición más vieja: sus partes llegan sin el gasto y no se sabe si sobran, así que
  se quedan hasta la edición siguiente. Quitarlas podía borrar una buena.
- Tres teléfonos que cambian a la vez el mismo saldo inicial.
- Un teléfono con una versión anterior que edite el saldo inicial mientras otro pasa una parte.

## Pruebas

`YalaTests/GruposYSaldoTarjeta24/`, `gateway/test/grupos-y-saldo-tarjeta-24/` y `webapp/test/paridad/sql/grupos_gestion.sh`.

## Para desplegar (Dan)

1. `web8_03_editar_gasto_conserva_cuotas.sql` en staging y después en producción. Marcha atrás: `web8_03_rollback.sql`.
2. El gateway.
