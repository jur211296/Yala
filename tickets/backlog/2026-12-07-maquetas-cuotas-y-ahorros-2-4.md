---
id: 2026-12-07-maquetas-cuotas-y-ahorros-2-4
status: backlog
priority: medium
area: planning
created: 2026-12-07
updated: 2026-12-09
source: Pedido de Jürgen (7-dic-2026, sesión 4 de 8 de maquetas 2.4). Diseño en docs/propuestas/cuotas-y-ahorros-2-4/. Lotes P04 y P06 del roadmap 2.4. Cards tablero-pagos-en-cuotas-registrar-una-compra-a-p-7jy1 y tablero-seguimiento-de-ahorros-con-metas-rhvi. Recoge las ideas de tickets/backlog/debt-tracking.md y savings-tracking.md
---
# Cuotas y préstamos, y ahorros con metas (2.4)

## Segunda vuelta (9-dic-2026): espera la elección de Jürgen

Jürgen respondió a la primera vuelta el 9-dic (16:05 Lima) y pidió una segunda. **Lo de abajo («Cuotas (P04,
recomendación A2)» y «Ahorros (P06, recomendación A1)») queda superado en lo que contradiga esto, y no se reescribe
hasta que él elija.** Maquetas de la segunda vuelta: artifact https://claude.ai/artifact/PEFrKAsposvrs8jDtEcade
(fuente: `docs/propuestas/cuotas-metas-2-4-segunda-vuelta/index.html`).

Ya decidido por Jürgen (no se reabre):

- Planificación pasa a cuatro chips: Presupuestos · **Planificados** (antes «Pagos planificados») · **Cuotas** · **Metas**.
- **Cuotas** = compras en cuotas con tarjeta de crédito. En la tarjeta es una sola compra; cada mes su cuota suma a lo
  que toca pagar de la tarjeta. **No crean pagos planificados.**
- **Préstamos del banco** viven dentro de Planificados con su avance y **sí crean** un pago planificado mensual.
- Una **cubeta es una cuenta**: cada meta se ata a una o varias cuentas y lo que entra en ellas llena las metas
  (9-dic, 17:28).
- Cuotas, préstamos y metas son **gratis**, sin candados ni muro de pago (9-dic, 19:38). Sustituye `pro: gratis` /
  `pro: dos` de la primera vuelta.

Decisiones abiertas. La elección se guarda en la base del artifact nuevo, colección `decisiones`, un documento por
decisión con `opcion`, `nota` y `cuando`. Entre paréntesis, la recomendación de la sesión:

| Documento | Pregunta | Opciones |
|---|---|---|
| `chips` | Cómo caben los cuatro chips | **A** fila desplazable como hoy · B segmentado · C título con menú |
| `registro_cuotas` | Desde dónde se registra una compra en cuotas | A desde el gasto («Pasar a cuotas») · B desde el chip · **C** los dos, mismo formulario |
| `gasto_cuotas` | Cómo cuenta en el gasto del mes | **A** entera el día de la compra · B repartida mes a mes (L) |
| `prestamos_lugar` | Dónde viven los préstamos en Planificados | **A** sección arriba de la lista · B segmento · C tarjeta que abre pantalla |
| `metas_base` | De dónde sale el dinero de las metas | **A** del saldo acumulado y luego de lo que entra · B solo lo que entra |
| `reparto` | Cómo se reparte lo que entra | **A** monto fijo · B porcentaje · C prioridad |
| `reparto_cuando` | Cuándo se reparte | **A** solo, al entrar · B propuesta que se confirma en la Bandeja |
| `saldo_baja` | Si la cuenta baja por un gasto ajeno | **A** primero lo sin asignar, luego pregunta · B proporcional · C menor prioridad |
| `metas_flujo` | Metas en el Flujo de caja | **A** línea «Para metas» que resta · B solo la marca del mes en que llegas |

Hallazgos medidos en el código que el lote tendrá que resolver (no son decisiones):

- **El facturado de la tarjeta cambia.** `CreditCardStatementLogic` calcula «Facturado» con la deuda al corte menos lo
  pagado: una compra en cuotas entera antes del corte saldría completa. Con Cuotas, lo que falta de cada compra se
  resta del facturado y se muestra aparte («En cuotas, por venir»); el aviso de la tarjeta dice qué cuotas incluye.
- **El interés de una cuota de tarjeta sube la deuda**: hay que anotarlo cada corte (la maqueta lo deja en la Bandeja
  para confirmar).
- Yala **no tiene mes financiero configurable**: «gasto del mes» es el mes del calendario.
- En el Flujo de caja el pago de la tarjeta es una fila informativa que no suma y las transferencias no cuentan; con
  `gasto_cuotas: A` no hace falta línea nueva de cuotas.

El mapa de escenarios del artifact (52, de ellos 11 agregados por la sesión) es la lista de casos que el lote debe
cubrir con pruebas.

**Primera vuelta.** Las maquetas están en el artifact
https://claude.ai/artifact/JuJaweDsosp1wch3PkeREf (fuente: `docs/propuestas/cuotas-y-ahorros-2-4/index.html`). La
elección se guarda en su base, colección `decisiones`, un documento por tema con `opcion` y `nota`:

- `cuotas`: `opcion` (A1…C3), `registro` (`proy` | `mov`), `pro` (`gratis` | `limite`).
- `ahorros`: `opcion` (A1…C3), `interes` (`proy` | `mov`), `pro` (`dos` | `todo` | `proy`).

Este ticket describe la **recomendación: cuotas A2 y ahorros A1**. Si Jürgen elige otra cosa, se reescriben las
secciones afectadas antes de encolarlo. Son dos lotes independientes (P04 y P06), los dos de tamaño L en el roadmap;
comparten el cálculo de interés y la pieza de Flujo de caja, así que conviene construir P04 primero.

## Cuotas (P04, recomendación A2)

### Qué cambia para la persona

- **Nuevo pago en cuotas.** El formulario de pago planificado gana «En cuotas»: monto financiado, número de cuotas,
  TEA y primer vencimiento. Yala calcula la cuota con el método francés y la muestra antes de guardar (S/ 10,000 a TEA
  18.5 % en 24 cuotas: S/ 494.88). Si el banco cobra otra cuota, se escribe la del banco y Yala recalcula la TCEA.
- **Sin intereses** es un interruptor del mismo formulario (la laptop en 6 cuotas de la tarjeta).
- **Ya llevo pagadas.** Al crear un préstamo empezado, se dice cuántas cuotas van pagadas y el calendario arranca ahí.
- **La fila** en Pagos planificados dice «Cuota 8 de 24» y lo que queda. **El detalle** trae el calendario (capital,
  interés y cuota por mes), el total de interés y la fecha de la última cuota.
- **Cada cuota se registra como un solo gasto**, como hoy un pago planificado. El interés se ve en el detalle y en los
  totales, no como movimiento aparte (opción `registro: proy`).
- **Con tarjeta.** Una compra en cuotas con tarjeta suma su cuota al pago de la tarjeta de cada mes, y el aviso de pago
  dice qué cuotas van dentro.
- **Flujo de caja.** Línea «Cuotas» con el mes en que termina cada una («en abril se liberan S/ 600.00»).
- **«Cuánto debo»** aparece como una línea bajo el «Te falta pagar» de Pagos planificados.
- **Gratis y sin límite** (`pro: gratis`): si faltara una cuota, el Flujo de caja y el aviso de la tarjeta darían mal.

### Qué se toca

- `Yala/Models/ScheduledPayment.swift`: campos nuevos y opcionales (cuotas totales, cuotas pagadas al crear, monto
  financiado, TEA, cuota del banco). Migración ligera de SwiftData; sync por iCloud y por la nube (`EntityEmissionMap`,
  `EntityApplyMap`, CSV mirror). **Columnas nuevas en el servidor: despliegue de Dan, antes del merge.**
- Cálculo en un helper puro y probado: cuota, calendario, TCEA por bisección, redondeo a céntimos con la última cuota
  absorbiendo el residuo.
- `Yala/App/Views/Planning/`: editor, fila y detalle con calendario.
- Flujo de caja (`Yala/App/Views/Reports/CashFlow/` y su lógica): línea «Cuotas» y su fin.
- `Yala/Services/CreditCardReminderScheduler.swift`: las cuotas dentro del aviso de pago de la tarjeta.
- Copy nuevo en los 16 idiomas (`.claude/rules/l10n.md`).

## Ahorros (P06, recomendación A1)

### Qué cambia para la persona

- **Chip «Metas» en Planificación.** Cada meta tiene nombre, objetivo, fecha opcional y **una cuenta**: el progreso es
  el saldo de esa cuenta (o la parte apartada de ella). Si la cuenta sube, la meta sube; no se anota dos veces.
- **Aporte mensual opcional** como pago planificado de transferencia: Yala avisa y el Flujo de caja lo descuenta.
- **Cada meta es un bolsillo: Agregar, Retirar y Usar.** «Usar» registra un gasto pagado desde la meta (marcado «de la
  meta»): la meta baja, «cuándo llegas» se recalcula y el gasto **no cuenta en el presupuesto del mes**.
- **Tasa de ahorro del mes** arriba de la lista: qué parte de lo que entra se aparta (ya existe la regla de Insights).
- **«Llegas en abril de 2027»** sale del Flujo de caja, con el mes marcado en su gráfica.
- **Cuentas de ahorro y depósitos a plazo con TREA.** La ficha de la cuenta muestra el interés ganado y el proyectado.
  El interés **se proyecta**, y un botón lo registra con el monto ya puesto cuando llega el estado de cuenta
  (`interes: proy`).
- **Dos metas gratis, sin límite con Pro** (`pro: dos`), como hoy presupuestos y cuentas.

### Qué se toca

- Modelo nuevo `Meta` (nombre, objetivo, fecha, cuenta, apartado) con su sync por iCloud y por la nube. **Tabla nueva
  en el servidor: despliegue de Dan, antes del merge.**
- `Yala/Models/Account.swift`: tasa (TREA) y vencimiento opcionales.
- `Yala/App/Views/Planning/PlanningView.swift`: chip «Metas», lista, detalle y editor.
- Ficha de cuenta en `Yala/App/Views/Accounts/`: interés ganado y proyectado, botón «Registrar interés».
- Flujo de caja: línea «Aportes a metas» y el mes en que se llega.
- `TransactionItem`: marca «pagado desde la meta» y su exclusión del cálculo de presupuestos (`Budget`).
- `Yala/App/Services/FeatureGateService.swift`: `ProFeature` nuevo para metas con `freeLimit` 2.
- Copy nuevo en los 16 idiomas.

## Criterios de aceptación

1. Un préstamo de S/ 10,000 a TEA 18.5 % en 24 cuotas muestra cuota S/ 494.88 e interés total S/ 1,877.09; la suma
   de las cuotas cuadra al céntimo con capital más interés.
2. Una cuota del banco de S/ 503.20 en el mismo préstamo da su TCEA, y el calendario usa esa cuota.
3. «Sin intereses» reparte el monto en cuotas iguales y la última absorbe el residuo de céntimos.
4. Marcar una cuota como pagada registra un solo gasto y la fila pasa a «Cuota 9 de 24».
5. Una compra en cuotas con tarjeta aparece dentro del pago de la tarjeta del mes y en su aviso.
6. La línea «Cuotas» del Flujo de caja desaparece el mes siguiente a la última cuota.
7. Una meta atada a una cuenta sube cuando sube el saldo de esa cuenta, sin otro registro.
8. La tercera meta sin Pro abre la hoja de Pro; con Pro no hay límite.
9. Un gasto «Usar» de S/ 380.00 baja la meta en S/ 380.00 y no suma en el presupuesto de su categoría.
10. El interés proyectado de un depósito a plazo no cambia ningún saldo hasta pulsar «Registrar interés».
11. Cuotas y metas viajan por iCloud y por la nube a un segundo dispositivo.
12. Fechas: el día 1 a medianoche no cuenta en dos meses (`CLAUDE.md`, «Cálculos con fechas»).

## Pruebas previstas

- Unit: el helper de cuotas (francés, sin interés, cuota del banco, residuo), el progreso de una meta y la proyección
  de «cuándo llegas».
- XCUITest: crear un préstamo en cuotas y ver su detalle; crear una meta atada a una cuenta; el límite de dos metas.
- Revisión de lógica cara: toca cálculos financieros, sync y migración, así que pasa por el paso 4 bis de `/gate`.
- Device-QA en el iPhone 14: sync entre dos dispositivos y el aviso de la tarjeta con una cuota dentro.
