---
id: 2026-12-17-web-app-paridad-6-cuotas
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-18
card: YAL-587
source: encargo 2026-12-18-web-app-paridad-6-cuotas (parte 6 de 9 de la paridad de Yala web con iOS)
---
# Yala web paridad 6/9: crear, editar y quitar compras en cuotas

Hasta hoy la pestaña Cuotas de la web solo mostraba las compras en cuotas y pedía el iPhone para todo lo demás. Ahora
«Nueva compra en cuotas» registra una compra con tarjeta de crédito (descripción, monto, tarjeta, fecha, categoría) con
su número de cuotas, la TEA si tiene intereses y la primera cuota, que se elige entre los pagos de la tarjeta con 0 a 3
meses de gracia. Abajo se ve la cuota, el interés y el total antes de guardar. En el detalle de cada compra aparecen
«Editar cuotas» (cuotas, TEA y primera cuota) y «Quitar las cuotas», que enseña cuántas cuotas y cuánto dejan de
repartirse antes de confirmar. Textos en 16 idiomas, con el copy de la app donde existe.

## Qué quedó

- **Worker**: `POST /api/cuotas/guardar` (crear o editar) y `POST /api/cuotas/cerrar` en `worker/escrituraCuotas.ts`,
  por `web_upsert_tx_item`. Una compra en cuotas es UN gasto de la tarjeta con `installment_count`,
  `installment_annual_rate` e `installment_first_due_date`, como `CompraEnCuotasService`; no hay un registro por cuota.
  La primera cuota sale del corte y el pago de la tarjeta (`primerPagoPorDefecto`) más la gracia; al editar se relee
  la base guardada y, con la misma gracia, la fecha no se mueve. Solo viajan las columnas que cambian.
- **Lectura**: `/api/cuotas` trae las tarjetas de crédito y, por compra, su tarjeta, su primera cuota y si se edita
  desde la web.
- **Página**: `Cuotas.tsx` y `cuotas.css`; textos `tCuotasEdicion`.
- **Pruebas**: `webapp/test/paridad/cuotas-escritura.test.ts` (20), con los casos de `CompraEnCuotasLogicTests`.
- **Sin SQL ni deploy nuevos**: las tres columnas ya estaban en el manifiesto con `safe: true`.

## Diferencias con el iPhone, a sabiendas

- «Adelantar cuotas» no existe en la app: lo que hay es «Quitar las cuotas» (la compra vuelve a ser un gasto normal y
  se factura entera en su corte), y eso es lo que hace `/api/cuotas/cerrar`. Un adelanto parcial pide una columna nueva:
  queda como decisión de producto.
- No se pregunta «Ya iba en cuotas / La paso ahora» al crear: la web crea siempre desde la fecha de la compra.
- No se deriva la TEA desde la cuota que da el banco.
- Las partes del saldo inicial en cuotas, los gastos de grupo y las transferencias no se editan desde aquí.
- Los intereses como gasto los sigue apuntando el iPhone al abrirse (`InteresCuotasService`).
