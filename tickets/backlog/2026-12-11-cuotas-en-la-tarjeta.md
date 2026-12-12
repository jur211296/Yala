---
id: 2026-12-11-cuotas-en-la-tarjeta
status: backlog
priority: high
area: accounts
created: 2026-12-11
updated: 2026-12-11
source: Pedido de Jürgen (11-dic-2026): «el monto que Yala dice que voy a pagar en el corte no cuadra con el banco». Card YAL-391 (https://linear.app/yala-pe/issue/YAL-391/cuotas-en-la-tarjeta-linea-apartada-y-monto-del-corte-que-cuadre-con). Maquetas en docs/propuestas/2026-12-11-cuotas-en-la-tarjeta/, publicadas en https://claude.ai/artifact/T5V9xUKzJw3Nmh15J1Ms8e. Diagnóstico y tests en tickets/done/2026-12-11-corte-cuadra-con-cuotas.md.
---
# Cuotas dentro de la tarjeta, y pasar a cuotas lo que ya iba en cuotas

Card: [YAL-391](https://linear.app/yala-pe/issue/YAL-391/cuotas-en-la-tarjeta-linea-apartada-y-monto-del-corte-que-cuadre-con).
Maquetas con «hoy vs propuesta»: `docs/propuestas/2026-12-11-cuotas-en-la-tarjeta/index.html`, publicado en
https://claude.ai/artifact/T5V9xUKzJw3Nmh15J1Ms8e. **Lo que Jürgen guarde ahí manda sobre este ticket**: abajo va lo
recomendado por defecto.

## Decisión de Jürgen (11-dic-2026, en el chat; manda sobre lo recomendado de abajo)

- **21:06 · Pregunta A: opción A.** Tres partes en la hoja de la tarjeta: «Pagas en el corte», «Próximo corte» y «En
  cuotas», que baja sola.
- **21:06 · Pregunta B: opción B.** La lista de compras en cuotas reusa Planificación › Cuotas; «En cuotas ›» de la
  tarjeta la abre filtrada por esa tarjeta.
- **21:06 · Pregunta C: opción B.** Pasar a cuotas lo de meses pasados, solo desde el detalle del gasto, con la pregunta
  «Ya iba en cuotas en el banco / La paso ahora».
- **21:06 · Además:** revisar con maquetas el fondo gris de los campos de los formularios.
- **22:28 · Encolar también lo que había quedado fuera, con lo recomendado:** el saldo inicial que traía cuotas (se
  puede pasar a cuotas una parte: monto, cuotas que quedan y próxima cuota; se guarda como compra en cuotas y el saldo
  inicial baja en ese monto) y las cuotas con intereses (opción a: el interés de cada cuota se apunta como gasto de la
  tarjeta el día del corte). Con esto, el punto 5 deja de estar pendiente de decisión.

## Lo que ya se sabe (medido el 11-dic-2026)

- **La cuenta del corte está bien.** `CreditCardStatementLogic.statement` coincide día a día con un banco escrito aparte
  (`YalaTests/Cuotas24/CorteCuadra/CorteCuadraConElBancoTests.swift`): cinco compras en cuotas sin intereses en meses
  distintos, compras normales, compra el día del corte y a medianoche del siguiente, pago parcial, pago de más, pago el
  mismo mes del corte y dos monedas. Si algo de aquí cambia la cuenta, esos tests tienen que seguir verdes.
- **El descuadre de Jürgen es de datos**: sus compras grandes de oct-nov en la tarjeta en soles están registradas
  enteras, sin cuotas (leído con el conector de Yala, solo lectura). Yala las factura completas.
- **Ya arreglado** (PR de la card): el uso de línea de la hoja de la tarjeta cuenta lo apartado en cuotas por venir.

## Lo que falta, en orden

### 1 · «Pasar a cuotas» de una compra que ya iba en cuotas (bug de cuenta; prioridad alta)

`CompraEnCuotasLogic.primerPagoAlPasarACuotas` pone la primera cuota en el corte siguiente a HOY cuando el corte de la
compra ya cerró. Es lo correcto si la persona pasa la compra a cuotas en el banco ahora; es incorrecto si la compra iba
en cuotas desde que la hizo (el caso de todo lo registrado antes de Cuotas 2.4). Medido en
`pasarACuotasHoy_unaCompraQueYaIbaEnCuotas_dejaDeFacturarLasCuotasQueYaCorren`: la laptop de S/ 6,399 en 12 cuotas
del 25 de septiembre, pasada a cuotas el 11 de diciembre, deja fuera 2 × S/ 533.25 del corte de noviembre.

- **Qué hacer:** en el editor (`CompraEnCuotasEditorView`, modo `.convertir`), si el corte de la compra ya cerró,
  preguntar «¿Desde cuándo va en cuotas en tu banco?» con dos opciones: «Desde la compra» →
  `primerPagoPorDefecto(fechaCompra:)` (ya existe) y «La acabo de pasar» → `primerPagoAlPasarACuotas` (lo de hoy). El
  selector de meses de gracia sigue igual sobre la base elegida. Al editar (`.editar`), cargar la base que lleva lo
  guardado (`mesesDeGracia` hoy solo mira hacia adelante: con una primera cuota anterior a la base sale 0 y al guardar
  la mueve).
- **Por qué no se hizo en el PR de la card:** `CompraEnCuotasLogic.swift` y `CompraEnCuotasEditorView.swift` los tocaba
  otra sesión a la vez (fila de cuotas en el detalle y primera cuota más clara, ticket
  `2026-12-11-cuotas-desde-el-registro.md`). Construir esto DESPUÉS de esa, sobre su editor.
- **Test:** el caso de arriba, con la opción «Desde la compra», tiene que dar el corte del banco al céntimo.
- **Hecho el 12-dic-2026 (card YAL-396):** con los textos de la maqueta («Ya iba en cuotas en el banco» / «La paso
  ahora»), en «Pasar a cuotas» y «Editar cuotas». Nota de cierre: `tickets/done/2026-12-11-cuotas-ya-iba-en-cuotas.md`.

### 2 · Pregunta A: cuánto de lo que debes es cuotas (recomendada: A, tres partes en la tarjeta)

En `HojaCuentaTarjetaEstado`: «Pagas en el corte» (hoy «Facturado»), «Próximo corte» (solo lo gastado desde el corte) y
«En cuotas · baja sola» (todo lo que las cuotas aún no facturan, incluida la cuota del corte siguiente). Las tres suman
lo que debes y la barra va en tres tramos. «En cuotas» con «5 compras · Ver ›» abre la lista (punto 3).
- Pide un `CreditCardStatementLogic.Statement` con la cuota del corte siguiente separada de lo gastado (hoy va dentro de
  `unbilled`): `unbilled = gastado + nextInstallments`. Añadir el campo, sin cambiar `billed`.
- Textos nuevos en los 16 idiomas (`L10n.CreditCardStatement`).
- Con dos monedas: tres cifras por moneda, apiladas, sin barra (como hoy).
- **Hecho el 12-dic-2026 (card YAL-397):** tres partes, barra en tres tramos y «Compras: N · Ver ›». `Statement` lleva
  `nextInstallments`, `installmentPurchases` y las cifras `spentSinceStatement`/`inInstallments`; `billed` no cambió.
  Textos en `Localizable.strings` (`cuotasTarjeta.*`). Nota de cierre: `tickets/done/2026-12-11-cuotas-tarjeta-tres-partes.md`.

### 3 · Pregunta B: la lista de compras en cuotas (recomendada: A, dentro de la tarjeta)

Pantalla empujada desde «En cuotas» de la tarjeta: «Quedan» (suma), «Este corte bajan» (la cuota del pago ABIERTO de la
tarjeta, no del mes del calendario) y una fila por compra con «Cuota k de n · S/ x», lo que queda después de este corte,
una barrita de progreso y «termina en <mes año>». Reusar `CuotasTarjetaLogic` añadiendo la fecha de fin
(`CuotasCalculo.fecha(cuota: n, primera:)`).
- **Bug a la vez:** `CuotasTarjetaLogic.resumen` («Este mes pagas en cuotas» del chip Cuotas) y
  `CompraEnCuotasLogic.estado` miran el mes del CALENDARIO de hoy. Con corte el 20 y pago el 5, el 22 de diciembre el
  chip dice la cuota de diciembre (ya pagada) y la tarjeta cobra la de enero. Pasar el pago abierto de cada tarjeta
  (`CreditCardStatementLogic.cycle(...).paymentDate`) en `CuotasTarjetaLogic.Compra` desde
  `CompraEnCuotasService.compra(of:)`, y usarlo en lugar de `hoy` cuando la tarjeta tiene día de corte.
- **Hecho el 12-dic-2026 (card YAL-397), con la opción B de Jürgen:** «Ver ›» empuja `CuotasListView(tarjeta:)` dentro
  de la hoja, con la tarjeta y sus líneas, «Este corte bajan» arriba y cada fila con «Cuota k de n · S/ x», lo que queda
  y «termina en <mes año>». El chip y la lista usan el pago abierto. **Sigue pendiente:** el detalle de una compra
  (`CompraEnCuotasDetailView`, «este mes / pagada / por venir») llama a `CompraEnCuotasLogic.estado` con el mes del
  calendario.

### 4 · Pregunta C: pasar a cuotas lo de meses pasados (recomendada: A, desde la tarjeta)

En la hoja de la tarjeta, «Pasar a cuotas una compra ›»: lista de las compras enteras más grandes de los últimos 12
meses de esa tarjeta (sin cuotas, gasto, no de grupo, sin ajuste de saldo; `offersInstallments`), ordenadas por monto,
con el corte en que entraron. Al elegir, el editor de cuotas con la pregunta del punto 1.
- **Saldo inicial con cuotas** (medido en `saldoInicialQueTraiaCuotas_yalaLoFacturaEntero`): hoy un saldo inicial no se
  puede pasar a cuotas. Propuesta: en esta lista sale también el saldo inicial de la tarjeta con «¿Cuánto de esto va en
  cuotas?» → monto, cuotas que quedan y próxima cuota; se guarda como una compra en cuotas ficticia y el saldo inicial
  baja en ese monto. Necesita decisión de Jürgen antes de construir (toca un ajuste de saldo).
- **Hecho el 12-dic-2026 (card YAL-399), saldo inicial con cuotas:** como la lista de esta sección quedó fuera (opción B
  de C), se ofrece en el detalle del registro «Saldo inicial»: «Cuotas · Pasar a cuotas una parte ›». La parte es un
  ajuste de saldo con cuotas (sin campo nuevo) y el saldo inicial baja en su monto. Nota de cierre:
  `tickets/done/2026-12-11-cuotas-saldo-inicial.md`.

### 5 · Cuotas con intereses (pendiente de decisión)

El banco cobra capital + interés en cada cuota; la deuda de Yala solo tiene el capital (la compra). Medido en
`cuotasConIntereses_elBancoCobraElInteresQueYalaNoTiene`: falta el interés de la cuota del corte. Y al pagar la cuota
con interés, la deuda de Yala baja de más. Opciones para decidir: (a) apuntar el interés de cada cuota como un gasto de
la tarjeta el día del corte (automático, se ve en Registros); (b) sumarlo solo a «Pagas en el corte» sin moverlo a la
deuda (descuadra la deuda cada mes que se paga). Recomendado: (a). Jürgen no tiene compras con intereses hoy.
- **Hecho el 12-dic-2026 (card YAL-400), con la opción a:** cada corte, el interés de la cuota se apunta solo como un
  gasto de la tarjeta el día del corte («Interés · Laptop, cuota 3 de 12»), sin duplicarse ni apuntar cortes futuros;
  «Con intereses» acepta la TEA o la cuota del banco. Nota de cierre: `tickets/done/2026-12-11-cuotas-con-intereses.md`.

### 6 · Fuera de alcance

Intereses por pago parcial, comisiones, seguros y membresía: Yala solo los ve si se registran. Se dice en la ayuda del
bloque, no se calcula.

## Accesibilidad (para 2, 3 y 4)

- Dynamic Type: a tamaños de accesibilidad cada cifra va en su línea, entera (`AdaptiveRowStack`); la barra se queda.
- VoiceOver: el bloque se lee «Pagas en el corte, S/ x, antes del <fecha>» · «Próximo corte, S/ x» · «En cuotas, S/ x,
  baja sola con cada cuota» · «Línea: n % usada, S/ x disponible de S/ y». La barra va `accessibilityHidden`. Cada fila
  de la lista: «Laptop, cuota 3 de 12, S/ 533.25 al mes, quedan S/ 4,799.25, termina en octubre de 2027».
- Ningún tramo depende solo del color: cada uno tiene su texto.

## Criterio de hecho

- Los tests de `YalaTests/Cuotas24/CorteCuadra/` siguen verdes y el de «pasar a cuotas una compra que ya iba en cuotas»
  pasa a cuadrar con la opción «Desde la compra».
- Con la cuenta de Jürgen: tras pasar a cuotas sus compras de oct-nov «desde la compra», «Pagas en el corte» es el
  pago del mes de su estado de cuenta del BCP (lo compara él).
