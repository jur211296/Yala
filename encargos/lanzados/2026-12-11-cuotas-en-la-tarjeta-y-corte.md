Yala
# El monto del corte de la tarjeta cuadra con el banco y maquetas de las cuotas dentro de la tarjeta
card: YAL-391
toca: Yala/App/Logic/CreditCardStatementLogic.swift, Yala/App/Logic/CreditCardStatementSummary.swift, Yala/App/Logic/Cuotas24/CuotasTarjetaLogic.swift, Yala/App/Views/Panel/Sheets/CreditCardStatementBlock.swift, Yala/App/Views/Panel/Sheets/HojaCuentaTarjeta/HojaCuentaTarjetaEstado.swift, Yala/App/Views/Panel/Sheets/HojaCuentaTarjeta/HojaCuentaTarjetaLogica.swift, YalaTests/Cuotas24/CorteCuadra/, docs/propuestas/2026-12-11-cuotas-en-la-tarjeta/, tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md, tickets/done/2026-12-11-corte-cuadra-con-cuotas.md
cierre: cierra-sola
esfuerzo: high

## Qué pidió Jürgen (11-dic)
Tiene en su tarjeta varias compras en cuotas sin intereses. De unos S/ 20 000 consumidos quiere saber cuánto es cuotas: esa parte de la línea está apartada y va bajando sola, no la paga entera en el corte. Quiere seguir cada compra en cuotas (cuántas quedan) y poder pasar a cuotas un gasto que ya está en la tarjeta de un mes. Y sobre todo: el monto que Yala dice que va a pagar en el corte hoy NO cuadra con el banco.

## Parte 1 · Que el corte cuadre (código)
- Hoy en `origin/2.4`: `CreditCardStatementLogic` separa Facturado, sin facturar y «En cuotas, por venir» (líneas ~170-199, con recortes `min/max`); hay `CuotasTarjetaLogic.swift`; «Pasar a cuotas» existe en el detalle del gasto.
- Encuentra todas las causas por las que el «a pagar en el corte» puede no cuadrar con el estado de cuenta del banco: cuota del mes que no entra o entra doble, compras pasadas a cuotas después de su corte, recortes que se comen cuotas, pagos parciales, intereses, cuotas sin intereses vs con intereses, moneda, día de corte/pago. Escribe primero tests con casos reales armados (varias compras en cuotas sin intereses en distintos meses + compras normales + un pago) en `YalaTests/Cuotas24/CorteCuadra/`, y arregla lo que falle con la mejor práctica.
- No toques `CompraEnCuotasLogic.swift` ni `CompraEnCuotasEditorView.swift` (hay otras sesiones de cuotas en curso sobre ellos). Si el arreglo los necesita, déjalo explicado en el ticket de backlog.
- No hay cifras reales de Jürgen. El iPhone 14 tiene su cuenta REAL con TestFlight: puedes mirarlo SOLO para leer el corte de sus tarjetas y comparar, sin modificar nada, sin crear datos, sin cerrar sesión ni tocar TestFlight; nunca su iPhone personal. Lo demás, en simulador con Yala Dev (`test@yala-app.pe`; no pidas ni busques su contraseña).

## Parte 2 · Maquetas de las cuotas dentro de la tarjeta (sin código)
- 2 o 3 opciones, con la recomendada marcada y en lenguaje de usuario, para: (a) ver en la tarjeta cuánto de lo consumido es cuotas (sin intereses aparte) como línea apartada que baja sola, frente a lo que se paga en el corte; (b) la lista de compras en cuotas con cuotas pagadas y restantes, cuánto baja cada mes y cuándo termina; (c) cómo encontrar «pasar a cuotas» para un gasto que ya está en un mes pasado de la tarjeta.
- Artifact visual de Claude con «hoy vs propuesta» y los casos de la Parte 1, en `docs/propuestas/2026-12-11-cuotas-en-la-tarjeta/` (nunca Markdown ni PDF como entregable). Ticket de implementación en `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md`; la nota de cierre va en `tickets/done/2026-12-11-corte-cuadra-con-cuotas.md`. Enlaza la card YAL-391 en ambos.
- Cubre Dynamic Type y VoiceOver.

## Reglas
- Compila una vez y corre solo los tests filtrados sin recompilar. Permiso para un segundo simulador.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». El diseño de la Parte 2 lo decide Jürgen.
- Commits y PR sin firma de IA. PR en auto-merge; cierra sin esperar el CI ni otros PR (rebasa una vez antes de abrirlo).
- Si pasas de 5 compactaciones, cierra con PR parcial y encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 (resuelto por la sesión, 11-dic-2026, modo semi)

Ficheros que se tocan (nota, no pregunta): `YalaTests/Cuotas24/CorteCuadra/` (nuevo), `HojaCuentaTarjetaLogica.swift` y
`HojaCuentaTarjetaEstado.swift` (uso de línea con las cuotas por venir), `qa/coverage/cuotas-2-4.json`, el artifact en
`docs/propuestas/2026-12-11-cuotas-en-la-tarjeta/`, el ticket de backlog y la nota de cierre.

1. **Cómo se prueba que «cuadra».** Un oráculo de banco escrito aparte en el test (cargos por ciclo, cuota del mes,
   arrastre de lo no pagado, saldo a favor) contra `CreditCardStatementLogic.statement`, día a día durante meses. Si la
   fórmula de Yala coincide con el oráculo, el descuadre no está en la cuenta sino en los datos o en lo que se enseña.
2. **Lo medido en la cuenta real (conector de Yala, solo lectura, sin cifras en nada publicado):** las compras grandes de
   oct-nov de «BCP Crédito» están registradas ENTERAS, sin cuotas. Es la causa que dijo Jürgen. Los gastos de grupo
   pagados con la tarjeta entran enteros (`GroupTransactionBridge.swift:641-647`): no son causa. No hizo falta el iPhone 14.
3. **Qué se arregla en código (dentro del `toca`):** el «uso de línea» de la hoja de la tarjeta no contaba lo que está
   en cuotas por venir; la línea apartada sí está usada. Se suma. El resto de la hoja (barra y cifras) no se mueve: eso
   es la Parte 2 y lo decide Jürgen.
4. **Qué NO se arregla aquí y va al ticket de backlog:** (a) «Pasar a cuotas» de una compra de un mes pasado pone la
   primera cuota en el corte siguiente a HOY (`primerPagoAlPasarACuotas`), y la compra ya estaba en cuotas en el banco
   desde su mes: Yala deja de facturar las cuotas que ya corren. Vive en `CompraEnCuotasLogic`/`CompraEnCuotasEditorView`,
   prohibidos (otra sesión). (b) Intereses de cuotas con TEA: el banco cobra capital + interés y la deuda de Yala solo
   tiene capital. (c) Un saldo inicial de la tarjeta que ya traía cuotas se factura entero. (d) «Este mes» del chip
   Cuotas mira el mes del calendario, no el pago abierto de la tarjeta. (e) Intereses por pago parcial y comisiones:
   Yala no los conoce si no se registran.
5. **Parte 2:** tres opciones por pregunta (a/b/c), recomendada marcada, Dynamic Type y VoiceOver en cada una, artifact
   público. El diseño lo elige Jürgen.

Decidido sin consultar: leer la cuenta real por el conector de Yala (solo lectura) en vez del iPhone 14; el uso de línea
cuenta las cuotas por venir.
