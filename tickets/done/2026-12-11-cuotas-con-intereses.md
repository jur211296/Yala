---
id: 2026-12-11-cuotas-con-intereses
status: done
priority: high
area: "cuotas, tarjetas"
created: 2026-12-11
updated: 2026-12-12
source: "encargo 2026-12-12-cuotas-con-intereses · punto 5 de tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md, opción a (Jürgen, 11-dic-2026, «encolar con lo recomendado») · card YAL-400"
---

# Cuotas: compras en cuotas con intereses

Card: [YAL-400](https://linear.app/yala-pe/issue/YAL-400/cuotas-compras-en-cuotas-con-intereses).
Construye el punto 5 de `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md` con la opción a.

## Qué cambia para quien usa la app

- **El interés se apunta solo.** En una compra en cuotas con intereses, cada corte de la tarjeta Yala apunta el interés
  de esa cuota como un gasto de la tarjeta, el día del corte: «Interés · Laptop, cuota 3 de 12», con la categoría de la
  compra. Se ve en Registros. Así «Pagas en el corte» es lo que pide el banco, al céntimo, y al pagar la cuota la deuda
  no baja de más.
- **Sin cortes futuros y sin duplicados.** Solo se apuntan los cortes que ya llegaron. Recalcular no repite nada; si dos
  teléfonos lo apuntan a la vez, queda uno.
- **Cambiar las cuotas lo corrige.** Otra TEA, otra primera cuota o quitar las cuotas corrigen o quitan los intereses
  apuntados. Pasar a cuotas una compra que «ya iba en cuotas en el banco» apunta también los cortes que ya pasaron.
- **TEA o cuota del banco.** En «Con intereses» se elige «TEA | Cuota del banco». Con la cuota del estado de cuenta,
  Yala dice la TEA que sale («Equivale a una TEA de 45.2 %»); si la cuota no alcanza o es imposible, lo dice y no deja
  guardar. Se guarda la TEA: al reabrir sale la TEA.
- El detalle de la compra ya no dice «anótalo cuando llegue»: dice que Yala lo apunta en cada corte.

## Cómo está hecho

- `InteresCuotasLogic` (pura): qué intereses tocan a una fecha (`apuntes`), el día del corte que cobra cada cuota
  (`fechaDelInteres`; sin día de corte, el día de pago), qué crear, corregir o borrar (`reconciliar`) y la TEA desde la
  cuota (`teaDesdeCuota`).
- `InteresCuotasService.reconciliar`: lee SwiftData y escribe. Corre al guardar cuotas (`CompraEnCuotasService.guardar`) y
  en el arranque y la vuelta a primer plano (`AppBootstrapper.processDueScheduledPayments`, que ya espera al almacén).
- **Sin campo nuevo en el modelo.** El gasto de interés lleva `metaRef = "cuotaInteres:<createdAt de la compra en ms>:<k>"`.
  `metaRef` ya viaja por iCloud y por el Modo Nube (v17): no hubo esquema de CloudKit ni manifest que tocar. Los lectores
  de metas (`MetaRef`) solo miran «uso:» e «interes» exactos.
- **Lo que no se toca:** un interés cuya compra no está en el teléfono (borrada, o aún no llegó por iCloud) se queda:
  es un cargo que el banco ya cobró. Dos compras creadas en el mismo milisegundo (una importación) no se reconcilian.

## Pruebas

- `YalaTests/Cuotas24/InteresCuotas/InteresCuotasLogicTests`: el caso del ticket cuadra con el banco al céntimo; con dos
  compras con intereses, una sin intereses y compras normales, pagando lo que pide el banco, cuadra cada día de 16 meses
  y la deuda termina en 0; también con pago el mismo mes del corte. Control sin el interés (no cuadra). Mutante «el
  interés va el día de pago»: 9 rojos.
- `InteresCuotasServiceTests`: crea uno por corte con categoría y nombre, es idempotente, corrige con otra TEA, quita sin
  intereses, funde duplicados, no toca intereses sin su compra; cableado del arranque y del guardado.
- `YalaTests/Cuotas24/CorteCuadra/` sigue verde. `cuotasConIntereses_elBancoCobraElInteresQueYalaNoTiene` sigue
  midiendo lo de antes (sin el interés apuntado falta el interés): el caso que cuadra al céntimo es
  `cuotasConIntereses_conElInteresApuntado_cuadraConElBancoAlCentimo`, en la carpeta de este lote.
- `YalaUITests/InteresCuotasUITests`: «Cuota del banco» con una cuota que no alcanza apaga «Guardar»; con la buena sale
  la TEA y, al guardar una compra cuyo corte ya pasó, el interés aparece en Registros.

## Fuera de alcance

- Intereses por pago parcial, comisiones, seguros y membresía (punto 6 del ticket).
- Un interés borrado a mano vuelve en la siguiente reconciliación (es lo que cobra el banco); para quitarlo, «Sin intereses».
- Cambiar solo el monto de la compra en «Editar registro» (sin tocar las cuotas) corrige los intereses al volver a
  primer plano, no al guardar.
