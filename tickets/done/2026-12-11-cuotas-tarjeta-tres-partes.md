---
id: 2026-12-11-cuotas-tarjeta-tres-partes
status: done
priority: high
area: accounts
created: 2026-12-11
updated: 2026-12-12
source: Puntos 2 y 3 de tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md, con las opciones elegidas por Jürgen el 11-dic-2026 (A · A y B · B). Card YAL-397 (https://linear.app/yala-pe/issue/YAL-397/cuotas-la-tarjeta-en-tres-partes-y-la-lista-de-cuotas-por-tarjeta).
---
# La tarjeta en tres partes y la lista de cuotas por tarjeta

Card: [YAL-397](https://linear.app/yala-pe/issue/YAL-397/cuotas-la-tarjeta-en-tres-partes-y-la-lista-de-cuotas-por-tarjeta).
Ticket madre: `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md` (puntos 2 y 3). Maquetas:
https://claude.ai/artifact/T5V9xUKzJw3Nmh15J1Ms8e.

## Qué cambia para quien usa la app

- **La hoja de una tarjeta de crédito reparte lo que debes en tres partes que suman:** «Pagas en el corte» (antes
  «Facturado»), «Próximo corte» (solo lo gastado desde el corte) y «En cuotas · baja sola» (lo que las cuotas aún no
  facturan, con la cuota del corte siguiente). La barra va en tres tramos. Sin compras en cuotas, la fila «En cuotas» no
  sale y la barra queda en dos tramos. Con dos monedas, tres cifras por moneda, apiladas, sin barra.
- **«Compras: N · Ver ›»** abre la lista de Cuotas con esa tarjeta elegida (solo sus compras y las de su línea en otra
  divisa), con el nombre de la tarjeta de título y «Este corte bajan» arriba.
- **Cada compra de la lista** dice «Cuota k de n · S/ x», a la derecha lo que queda después de este corte con «queda ·
  termina en <mes año>», y la barrita de avance. Se ve igual en Planificación › Cuotas.
- **Arreglo:** «Este mes pagas en cuotas» y la cuota de cada compra miraban el mes del calendario. Ahora miran el pago
  abierto de la tarjeta: con corte el 20 y pago el 5, el 22 de diciembre ya dicen la cuota de enero, la que cobra la
  tarjeta. Sin día de corte, como antes.

## Qué se tocó

- `CreditCardStatementLogic.Statement`: `nextInstallments` (la cuota del corte siguiente, dentro de `unbilled`),
  `installmentPurchases` (las compras vivas en el pago abierto: las mismas que la lista) y las cifras derivadas
  `spentSinceStatement` y `inInstallments`. `billed` no cambia.
- `CuotasTarjetaLogic`: `pagoAbierto`, `principalID`, `Fila.termina` y `deLaTarjeta`. `CompraEnCuotasService.compras`
  le pasa a cada compra la principal de su tarjeta y su pago abierto (los días de la principal, también para una línea).
- `HojaCuentaTarjetaEstado` / `HojaCuentaTarjetaLogica.reparto(facturado:proximoCorte:enCuotas:lineas:)`;
  `CuotasListView(tarjeta:nombreTarjeta:)` y la fila; textos en `Localizable.strings` (bloque `cuotasTarjeta.*`, 16
  idiomas) vía `L10n+CuotasTarjeta.swift`. No van en `HojaCuentaTarjeta.strings`: su test fija que esa tabla tiene 5
  claves.

## Pruebas

`YalaTests/Cuotas24/TarjetaTresPartes/TarjetaTresPartesTests.swift`: las tres partes suman la deuda y «Pagas en el corte»
no cambia; compra en cuotas después del corte; sin cuotas; pago de más; compra terminada; barra en tres tramos; pago
abierto; el bug del mes del calendario (un mutante que vuelve a `hoy` la tumba); «termina en»; filtro por tarjeta;
«Compras: N» de la hoja = compras de la lista (lo cazó el revisor con la checklist); textos que resuelven. `CorteCuadra`
sigue verde. Simulador: hoja y lista antes y después, con texto grande y lo que lee VoiceOver
(https://claude.ai/artifact/WaW8ppqc3jotR3MnDsoFJ3).

## Saltado o asumido sin preguntar

- No se probó en un iPhone físico (el encargo no lo permite): todo en el simulador y con pruebas.
- Las capturas se hicieron con datos creados a mano en el simulador (no hay semilla con cuotas y `Yala/Seed` no estaba
  en el encargo).

## Decidido sin consultar

- Sin nada en cuotas, la fila «En cuotas» no sale y la barra queda en dos tramos.
- Una compra cuya última cuota es la del pago abierto cuenta en «Compras: N» aunque «En cuotas» diga S/ 0 (así coincide
  con la lista, que la enseña como «Cuota n de n»).
- La lista desde la tarjeta se empuja dentro de la hoja (no cambia a la pestaña Planificación) y sin el selector
  Compras · Ventas.
- «Compras: 5» en vez de «5 compras»: la tabla no tiene plurales y el polaco o el japonés no caben en «una / varias».
- El tramo de «En cuotas» de la barra usa el segundo acento del tema.

## Lección

Un índice de textos con su número de claves fijado en un test (`HojaCuentaTarjetaTextosTests`) no admite claves de otro
encargo: mirar qué fija el test de una tabla antes de elegirla.

## Queda fuera

- **`CompraEnCuotasLogic.estado` sigue con el mes del calendario** cuando se le llama sin el pago abierto: la lista ya
  le pasa el pago abierto, pero el detalle de una compra (`CompraEnCuotasDetailView`, «este mes / pagada / por venir»)
  aún no. Lo lleva otra pieza.
- Con intereses, «En cuotas» de la hoja va en capital y «En cuotas, por venir» de la lista con interés (ya era así).
  Entra con el punto 5.
- «Este mes pagas en cuotas» de Planificación › Cuotas ahora suma el pago abierto: con corte el 20 y pago el 5, el
  22-dic enseña la cuota de enero bajo «Este mes». El rótulo no se tocó.
- Puntos 4 y 5 del ticket madre (lista de compras grandes desde la tarjeta, saldo inicial con cuotas, intereses).
