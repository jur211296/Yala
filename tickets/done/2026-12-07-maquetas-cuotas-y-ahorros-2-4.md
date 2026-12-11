---
id: 2026-12-07-maquetas-cuotas-y-ahorros-2-4
status: done
priority: medium
area: planning
created: 2026-12-07
updated: 2026-12-10
source: Pedido de Jürgen (7-dic-2026, sesión 4 de 8 de maquetas 2.4). Diseño en docs/propuestas/cuotas-y-ahorros-2-4/. Lotes P04 y P06 del roadmap 2.4. Cards tablero-pagos-en-cuotas-registrar-una-compra-a-p-7jy1 y tablero-seguimiento-de-ahorros-con-metas-rhvi. Recoge las ideas de tickets/backlog/debt-tracking.md y savings-tracking.md
---
# Cuotas y préstamos, y ahorros con metas (2.4)

## Segunda vuelta (9-dic-2026): lo que eligió Jürgen

Jürgen respondió a la primera vuelta el 9-dic (16:05 Lima) y eligió sobre la segunda. Maquetas de la segunda vuelta:
artifact https://claude.ai/artifact/PEFrKAsposvrs8jDtEcade (fuente:
`docs/propuestas/cuotas-metas-2-4-segunda-vuelta/index.html`). Lo de la primera vuelta (recomendaciones A2 y A1) queda
superado en lo que contradiga esto.

Decidido por Jürgen (no se reabre):

- Planificación con chips en una fila desplazable, como hoy: Presupuestos · **Planificados** (antes «Pagos
  planificados») · **Cuotas** · **Metas** (Metas llega con P06).
- **Cuotas** = compras en cuotas con tarjeta de crédito. En la tarjeta es una sola compra; cada mes su cuota suma a lo
  que toca pagar de la tarjeta. **No crean pagos planificados.**
- `registro_cuotas: C`: se registra desde el gasto («Pasar a cuotas») y desde el chip, con el mismo formulario.
- `gasto_cuotas: A`: la compra cuenta entera en el gasto y en el presupuesto el día de la compra; las cuotas no vuelven
  a contar. Por eso el Flujo de caja no gana línea nueva.
- **Préstamos del banco** viven dentro de Planificados con su avance y **sí crean** un pago planificado mensual
  (`prestamos_lugar: A`, sección arriba de la lista).
- Una **cubeta es una cuenta**: cada meta se ata a una o varias cuentas y lo que entra en ellas llena las metas
  (9-dic, 17:28).
- Cuotas, préstamos y metas son **gratis**, sin candados ni muro de pago (9-dic, 19:38).
- «Gasto del mes» es el mes del calendario: Yala no tiene mes financiero configurable.

Las decisiones de Metas (`metas_base`, `reparto`, `reparto_cuando`, `saldo_baja`, `metas_flujo`) se leen en la base del
artifact, colección `decisiones`, al construir P06.

## Cuotas (P04): construido el 10-dic-2026

### Qué cambia para la persona

- **Chip «Cuotas»** en Planificación: las compras en cuotas agrupadas por tarjeta, con lo que falta por venir de cada
  una. Su «+» abre el formulario de compra en cuotas.
- **«Pasar a cuotas»** en el detalle de un gasto con tarjeta de crédito abre el mismo formulario con el gasto puesto:
  número de cuotas, con o sin intereses (TEA) y el mes del primer pago. La cuota se ve antes de guardar; con intereses,
  método francés en céntimos y la última absorbe el residuo. Desde el chip, el formulario crea el gasto en la fecha de
  la compra.
- **La compra es un solo gasto, entero, el día de la compra.** No crea pagos planificados.
- **Estado de cuenta de la tarjeta.** «Facturado» resta lo que aún no factura cada compra en cuotas y lo enseña aparte
  («En cuotas, por venir»). El aviso de pago dice qué cuotas incluye («Celular (4 de 10)»).
- **Préstamos del banco** arriba de Planificados, con su avance («Cuota 8 de 24»): monto financiado, TEA, número de
  cuotas, primer vencimiento, cuota del banco si es otra (y su TCEA), «ya llevo pagadas» y «sin intereses». S/ 10,000 a
  TEA 18.5 % en 24 cuotas: S/ 494.88, interés total S/ 1,877.09. Crean su pago planificado mensual, que se apaga solo
  tras la última cuota.
- Viaja por iCloud (siete campos `CD_`, pendientes de desplegar a Production) y por Modo Nube (manifest v16, apunte por
  columna con un servidor viejo).

### Qué quedó fuera de P04

- **El interés de una cuota de tarjeta** no se anota solo en cada corte: pedía la Bandeja (`InboxDraft` y su servicio),
  fuera del lote. Queda como propuesta en el informe de cierre del PR.
- **La fila «En cuotas, por venir» en la ficha de la tarjeta** (`HojaCuentaTarjetaEstado`): el dato está calculado y se
  ve en el chip Cuotas; la fila en la ficha queda como propuesta.
- **Escenarios del artifact que piden modelo o flujo propio**, con su ticket
  `tickets/backlog/2026-12-10-cuotas-escenarios-fuera-de-p04.md`: pagar por adelantado o cancelar la deuda, devolución,
  editar el monto de una cuota, importar «cuota 3/10» desde el correo, adelanto parcial y refinanciación de préstamos,
  aviso del planificado «Pagar Visa» duplicado y «Préstamo recibido».

## Ahorros (P06): construido el 10-dic-2026

Decisiones de Jürgen del 10-dic (t2340u-1, «Todas las recomendadas»), leídas de la colección `decisiones` del artifact:

| Decisión | Elección | Qué hace la app |
|---|---|---|
| `chips` | A | Planificación con una fila de chips que se desplaza: Presupuestos · Planificados · Cuotas · **Metas** |
| `metas_base` | A | Una meta arranca con una parte del saldo que ya tienen sus cuentas; después se llena con lo que entra |
| `reparto` | A | Cada meta recibe un monto fijo al mes de lo que entra en sus cuentas |
| `reparto_cuando` | A | El reparto se hace solo al entrar el dinero, sin pasar por la Bandeja |
| `saldo_baja` | A | Si una cuenta baja por un gasto ajeno, primero sale de lo no asignado; si no alcanza, la app pregunta de qué meta |
| `metas_flujo` | A | El mes del Flujo de caja enseña «Para metas» y lo que queda después de tus metas |

### Qué cambia para la persona

- **Chip «Metas» en Planificación.** Cada meta tiene nombre, objetivo, fecha opcional y una o varias cuentas que la
  llenan. Arriba, lo que hay en tus metas y la tasa de ahorro del mes (qué parte de lo que entró fue a tus metas).
- **Lo que ya hay y lo que entra.** Al crearla eliges cuánto apartar de cada cuenta; después cada ingreso a esas cuentas
  le da su monto del mes. Lo que sobra queda «sin asignar» y la lista lo avisa.
- **Agregar, Retirar y Usar.** «Usar» registra un gasto pagado desde la meta: la meta baja y el gasto no cuenta en el
  presupuesto del mes.
- **«Llegas en …»** con el ritmo de los últimos meses, y en el detalle la proyección por meses.
- **TREA de la cuenta.** El interés del mes se proyecta sin tocar ningún saldo; «Registrar interés» lo anota y lo
  reparte entre las metas de esa cuenta en proporción a lo que cada una tiene.
- **Flujo de caja.** El mes enseña «Para metas» (lo que falta apartar ese mes) y «Después de tus metas». El saldo
  proyectado no cambia: el dinero apartado sigue en la cuenta.
- Gratis y sin límite de metas. Compartir una meta con un Grupo queda fuera.
- Viaja por iCloud (`CD_SavingsGoal` y tres campos, pendientes de desplegar a Production) y por Modo Nube (manifest v17:
  tabla `savings_goals`, `accounts.annual_yield_rate`, `term_deposit_maturity` y `tx_items.meta_ref`). Sin el
  despliegue, la app funciona igual con iCloud y en la nube apunta las metas y las sube al llegar la v17.

## Criterios de aceptación

1. Un préstamo de S/ 10,000 a TEA 18.5 % en 24 cuotas muestra cuota S/ 494.88 e interés total S/ 1,877.09; la suma
   de las cuotas cuadra al céntimo con capital más interés.
2. Una cuota del banco de S/ 503.20 en el mismo préstamo da su TCEA, y el calendario usa esa cuota.
3. «Sin intereses» reparte el monto en cuotas iguales y la última absorbe el residuo de céntimos.
4. Marcar una cuota como pagada registra un solo gasto y la fila pasa a «Cuota 9 de 24».
5. Una compra en cuotas con tarjeta aparece dentro del pago de la tarjeta del mes y en su aviso.
6. ~~La línea «Cuotas» del Flujo de caja~~: superado por `gasto_cuotas: A` (el Flujo de caja no gana línea).
7. Una meta atada a una cuenta sube cuando sube el saldo de esa cuenta, sin otro registro.
8. ~~La tercera meta sin Pro abre la hoja de Pro~~: superado, las metas son gratis y sin límite (9-dic).
9. Un gasto «Usar» de S/ 380.00 baja la meta en S/ 380.00 y no suma en el presupuesto de su categoría.
10. El interés proyectado de un depósito a plazo no cambia ningún saldo hasta pulsar «Registrar interés».
11. Cuotas y metas viajan por iCloud y por la nube a un segundo dispositivo.
12. Fechas: el día 1 a medianoche no cuenta en dos meses (`CLAUDE.md`, «Cálculos con fechas»).

## Pruebas previstas

- Unit: el helper de cuotas (francés, sin interés, cuota del banco, residuo), el progreso de una meta y la proyección
  de «cuándo llegas».
- XCUITest: crear un préstamo en cuotas y ver su detalle; crear una meta atada a una cuenta (`Metas24UITests`). El
  límite de dos metas se retiró con «gratis y sin límite».
- Revisión de lógica cara: toca cálculos financieros, sync y migración, así que pasa por el paso 4 bis de `/gate`.
- Device-QA en el iPhone 14: sync entre dos dispositivos y el aviso de la tarjeta con una cuota dentro.
