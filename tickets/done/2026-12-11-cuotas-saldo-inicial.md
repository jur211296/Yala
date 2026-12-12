---
id: 2026-12-11-cuotas-saldo-inicial
status: done
priority: high
area: "cuotas, tarjetas"
created: 2026-12-11
updated: 2026-12-12
source: "encargo 2026-12-12-cuotas-saldo-inicial · punto 4 (solo el saldo inicial) de tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md · decisión de Jürgen del 11-dic 22:28 («encolar con lo recomendado») · card YAL-399"
---

# Cuotas: pasar a cuotas una parte del saldo inicial de la tarjeta

Card: [YAL-399](https://linear.app/yala-pe/issue/YAL-399/cuotas-pasar-a-cuotas-una-parte-del-saldo-inicial-de-la-tarjeta).
Construye la parte del saldo inicial del punto 4 de `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md`.

## Qué cambia para quien usa la app

Si al crear la tarjeta en Yala pusiste como saldo inicial toda la deuda del banco, y una parte ya iba en cuotas, Yala
la facturaba entera en el primer corte. Ahora, en el detalle del registro **«Saldo inicial»** de una tarjeta que debe
algo, sale la fila **«Cuotas · Pasar a cuotas una parte ›»**. Abre un formulario:

- **«¿Cuánto de esto va en cuotas?»**: el monto (lo que falta pagar de esa compra, contando la próxima cuota), con el
  tope de lo que debe el saldo inicial.
- **Cuotas que quedan** (1 a 60), **monto de cada cuota** (se calcula solo; si se cambia, el monto pasa a cuota ×
  cuotas) y **próxima cuota** (el pago abierto de la tarjeta y los 11 siguientes; sin día de pago, una fecha a mano).
- **«Así queda»**: saldo inicial, en cuotas y lo que debes, que no cambia.

Al guardar, la parte queda como un registro «Saldo inicial en cuotas» (un ajuste de saldo: no cuenta como gasto) y el
saldo inicial baja en ese monto. La tarjeta la factura como cualquier compra en cuotas: «Pagas en el corte» deja de
incluirla entera. Se puede repetir para varias compras. Cada parte se edita desde su detalle en Registros, y desde
Planificación › Cuotas se edita o se **devuelve al saldo inicial**.

## Qué se tocó

- `Logic/Cuotas24/SaldoInicialEnCuotas/`: la lógica pura (qué es una parte, el reparto al céntimo, el tope, cuota y
  monto, la próxima cuota) y el servicio que escribe (pasar, cambiar, devolver, mover la fecha).
- `Views/Planning/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasView`: el formulario.
- `InitialBalanceService`: cuando el saldo inicial cambia de fecha, sus partes se mueven con él.
- Fuera del `toca:`, pocas líneas: `TransactionDetailSheet` (la fila en el saldo inicial y en la parte),
  `CompraEnCuotasDetailView` (una parte se edita y se devuelve con lo suyo), `NewTransactionView` (editar la parte
  desde Registros no le quita las cuotas), `ImportUndoService` (deshacer una importación devuelve también la fecha de
  las partes), la semilla de QA `tarjeta-saldo-inicial` (`DevSeedService`, `DevSeedAccountLines`) y
  `qa/coverage/cuotas-2-4.json`.
- Textos: tabla nueva `SaldoInicialCuotas.strings` en los 16 idiomas.
- Sin cambio de esquema: ni iCloud ni Modo Nube. La parte usa los campos de cuotas que ya existen.

## Pruebas

- `YalaTests/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasTests` (4 suites): el reparto deja lo que debes igual
  al céntimo (seis casos con céntimos de coma flotante); tope y validación; cuota ↔ monto; la próxima cuota en sus
  bordes (pago hoy, pago igual al corte, pago antes del corte, solo día de pago, día 1, días inválidos).
- **El corte cuadra con un banco escrito aparte** (no el de `CorteCuadra`): el caso de
  `saldoInicialQueTraiaCuotas_yalaLoFacturaEntero` pasado entero a cuotas cuadra en tres cortes (antes pedía 3,600 y el
  banco 400); una historia mezclada (saldo inicial 5,000 con 3,600 en 9 cuotas, una compra y dos pagos) cuadra en siete
  momentos, con la deuda de siempre. El uso de línea no cambia al pasar a cuotas.
- Servicio con SwiftData: pasar, varias partes y el tope, cambiar, devolver, devolver sin saldo inicial, cambiar sin
  saldo inicial, y las partes que siguen la fecha del saldo inicial. Textos en los 16 idiomas y cableado.
- `YalaUITests/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasUITests`: desde el detalle del saldo inicial se pasan
  3,600 a 6 cuotas; la cuota sale 600; «Así queda» dice 400 / 3,600 / 4,000; al guardar el saldo inicial baja a 400 y
  la parte sale en Registros con «6 cuotas · Cuota 1 de 6», y su edición carga el monto sin «Devolver». Verde.
- Gate: build de las dos schemes; 622 casos de 90 suites del alcance (un rojo del barrido de tasas, arreglado: ver
  Revisor); 98 casos de 22 clases de interfaz (el mío cayó una vez por el teclado y pasó con «Listo»); índices y los 38
  pasos del job `coverage-index`. Tras el rebase sobre la tarjeta en tres partes: 105 casos de 11 suites en verde (las mías, `CorteCuadra`, `TarjetaTresPartes`, `YaIbaEnCuotas`, `CompraEnCuotasLogic`, el aviso de la tarjeta, `InitialBalanceService` y el barrido de tasas).

## Revisor con checklist

Un revisor, tres ítems del selector y seis escritos para el cambio (S1-S6). Ronda 1: seis hallazgos; ronda 2: todos
cerrados.

- S1 · cambiar una parte con el saldo inicial borrado perdía la diferencia: **arreglado** (va a un saldo inicial nuevo).
- S2 · la frase de la próxima cuota prometía que su cuota sale en «Pagas en el corte»; no es así si el saldo inicial es
  de después del corte: **texto corregido y caso fijado** (pasa igual sin cuotas; la deuda cuadra).
- S3 · editar la parte desde Registros (editor normal) le quitaba las cuotas: **arreglado**.
- S4 · tras «Devolver», la hoja del detalle de Cuotas podía montar el editor de compras con la parte borrada:
  **arreglado**; además el detalle se cierra.
- S5 · deshacer una importación devolvía la fecha del saldo inicial y no la de sus partes: **arreglado**. Borrar la
  parte o el saldo inicial en Registros: **decisión** (abajo).
- S6 · sync sin campos nuevos: cumple.
- El barrido `ManualWriteRateQualityTests` cazó la parte creada sin decidir la provisionalidad de su tasa:
  **arreglado** (nace provisional y el recálculo la decide).

## Saltado o asumido sin preguntar

- La entrada va en el detalle del registro «Saldo inicial», no en el formulario de la cuenta (que edita el saldo de hoy)
  ni en `AccountLineBalanceEditor` (solo líneas de otra divisa); para eso se tocaron `TransactionDetailSheet` y
  `CompraEnCuotasDetailView`, fuera del `toca:`. Nadie más los tenía abiertos.
- Textos en una tabla nueva, `SaldoInicialCuotas.strings`, en vez de `Localizable.strings`: el PR de la tarjeta en tres
  partes editaba ese fichero en los 16 idiomas a la vez.
- Semilla de QA nueva `tarjeta-saldo-inicial` (Visa QA con S/ 4,000 de saldo inicial) para la prueba de interfaz y las
  capturas.
- «Listo» sobre el teclado del formulario (molde de Dividir boleta): el teclado numérico no tiene Intro y tapaba «Así
  queda».

## Decidido sin consultar

- La parte es un ajuste de saldo con cuotas, no una compra: no cuenta como gasto en ningún total y no necesita campo
  nuevo (descartado un tipo nuevo de ajuste: 221 lecturas del campo y las versiones anteriores).
- Cuotas que quedan: de 1 a 60. Próxima cuota por defecto: el pago abierto de la tarjeta (en el banco esa cuota ya está
  facturada). Sin intereses (va en su propia pieza).
- Cambiar la cuota a mano recalcula el monto (cuota × cuotas).
- «Devolver al saldo inicial» solo desde Planificación › Cuotas: el detalle de Registros seguiría pintando la parte ya
  borrada.
- Borrar la parte o el saldo inicial desde Registros es borrar un ajuste de saldo, como hoy: lo que debes cambia en ese
  monto. No pasa por «Devolver».

## Encontrado

- Un saldo inicial fechado después del último corte (tarjeta creada a mitad de ciclo) se lee entero como «gastado desde
  el corte»; el banco ya lo facturó. Pasa con y sin cuotas; viene de cómo se fecha el saldo inicial.
- Dos teléfonos que pasan partes del mismo saldo inicial antes de sincronizar se pisan su importe (gana el último) y la
  suma deja de cuadrar. Mismo riesgo que cualquier edición del saldo inicial.
- `TransactionCSVImportService` fija la fecha de un saldo inicial importado sin mover partes: solo alcanza a una parte
  que ya quedó sin saldo inicial.
- El guardado del servicio hace `rollback` sobre el contexto compartido si falla, como `CompraEnCuotasService`.

## Lección

Un registro que gana un papel nuevo (un ajuste de saldo que ahora lleva cuotas) hereda todos los caminos que ya
tocaban su tipo: el editor normal, el deshacer de una importación, el borrado. El revisor encontró tres de ellos
buscando quién lee `balanceAdjustmentType`; esa búsqueda va antes de escribir, no después.
