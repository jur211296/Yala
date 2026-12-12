---
id: 2026-12-11-cuotas-desde-el-registro
status: backlog
priority: medium
area: planning
created: 2026-12-11
updated: 2026-12-11
source: Pedido de Jürgen (11-dic-2026, capturas del iPhone con la build 1 de 2.4). Card YAL-384 (https://linear.app/yala-pe/issue/YAL-384/maquetas-cuotas-desde-el-registro-y-primera-cuota-mas-clara). Maquetas en docs/propuestas/2026-12-11-cuotas-desde-el-registro/. Completa la decisión `registro_cuotas: C` de tickets/done/2026-12-07-maquetas-cuotas-y-ahorros-2-4.md.
---
# Cuotas desde el registro, y una primera cuota que se entienda

Card: [YAL-384](https://linear.app/yala-pe/issue/YAL-384/maquetas-cuotas-desde-el-registro-y-primera-cuota-mas-clara).
Maquetas con «hoy vs propuesta»: `docs/propuestas/2026-12-11-cuotas-desde-el-registro/index.html`, publicado en
https://claude.ai/artifact/1ouYeim6YrBjXRog2MPbFH (lo que Jürgen guarde ahí manda sobre este ticket).

**Jürgen eligió (11-dic-2026, 18:27): 1A · 2A · 3B · 4A.** Manda sobre lo de abajo. **Los cuatro están hechos** (11-dic).

| Punto | Elección | Estado |
|---|---|---|
| 1 · Fila «Cuotas» en el detalle | A | **Hecho** (11-dic, [YAL-385](https://linear.app/yala-pe/issue/YAL-385/cuotas-fila-en-el-detalle-y-primera-cuota-con-corte-y-dia-de-pago), `tickets/done/2026-12-11-cuotas-fila-detalle-y-primera-cuota.md`) |
| 2 · Chip en el editor de la Bandeja | A | **Hecho** (11-dic, [YAL-386](https://linear.app/yala-pe/issue/YAL-386/cuotas-desde-el-registro-chip-junto-a-yo-en-nuevo-registro-y-bandeja), `tickets/done/2026-12-11-cuotas-chip-registro-y-bandeja.md`). Abre el mismo formulario antes de aprobar, como 3B |
| 3 · Chip junto a «Yo» en Nuevo registro | **B, no la A recomendada**: el chip abre el formulario completo de cuotas **antes de guardar** (la sección 3 de abajo describe la A) | **Hecho** (11-dic, YAL-386) |
| 4 · La primera cuota dice corte y día de pago | A | **Hecho** (11-dic, YAL-385). Añade un quinto caso que la maqueta no tenía: compra pasada a cuotas con su corte ya cerrado |

## Qué pasa hoy (medido en `origin/2.4`, 11-dic-2026)

1. **«Pasar a cuotas» casi no se ve.** En el detalle de un gasto con tarjeta de crédito es una tarjeta aparte DEBAJO de
   la de detalles (`TransactionDetailSheet.installmentsCard`). La hoja abre a media altura y el pie (Duplicar ·
   Recurrente · Eliminar) la tapa: hay que desplazar para verla. El propio XCUITest de cuotas tiene que arrastrar la
   hoja para tocarla (`Cuotas24UITests.traerSobreElPie`).
2. **La Bandeja nunca ofrece cuotas.** Ni el editor del borrador (`InboxDraftEditSheet`) ni la aprobación por deslizar
   o en lote mencionan cuotas: solo se puede pasar a cuotas después, desde el detalle del registro.
3. **El formulario de gasto no tiene cuotas.** La decisión `registro_cuotas: C` (7-dic) decía «el formulario de gasto,
   con una tarjeta de crédito elegida, muestra "Pagar en cuotas"». El lote P04 construyó las otras dos entradas (el
   chip Cuotas de Planificación y «Pasar a cuotas» en el detalle) y esta no; tampoco quedó en
   `2026-12-10-cuotas-escenarios-fuera-de-p04.md`. Es un hueco de la decisión, no una idea nueva.
4. **«Primera cuota: feb. 2027» es correcto pero no se explica.** `CompraEnCuotasLogic.primerPagoPorDefecto` pone la
   primera cuota en el pago del corte que cierra después de la compra: compra del 11 dic con corte el 10 y pago el 5 →
   entra en el corte del 10 ene → se paga el 5 feb. El selector solo dice el mes. El pie que nombra el día («Se paga
   con tu tarjeta el …») **desaparece al encender «Con intereses»**: lo sustituye el pie de la TEA
   (`CompraEnCuotasEditorView.cuotasSection`).

## Lo recomendado (por defecto)

### 1 · «Pasar a cuotas» en la tarjeta de detalles (opción A)

Una fila **Cuotas** dentro de la tarjeta de detalles, justo debajo de **Cuenta**, solo cuando hoy se ofrece
(`offersInstallments`: gasto, tarjeta de crédito, sin ajuste de saldo, no de grupo).
- Sin cuotas: «Cuotas · Pasar a cuotas ›».
- Con cuotas: «Cuotas · 6 cuotas · Cuota 2 de 6 ›» (el detalle que hoy da `installmentsDetail`).
- Toca → el mismo `CompraEnCuotasEditorView` (`.convertir` / `.editar`). Se retira la tarjeta suelta de debajo.
- Alternativas en el artifact: B, botón en el pie junto a Recurrente; C, cápsula bajo el importe.

### 2 · El chip de cuotas también en el editor de la Bandeja (opción A)

El mismo chip del punto 3 en `InboxDraftEditSheet`, al lado de «Yo» (`groupChip`), con las mismas reglas. Al
guardar con más de una cuota, el borrador se aprueba con esas cuotas y se abre «Editar cuotas».
- Deslizar para aprobar y aprobar en lote **no preguntan**: se pasa a cuotas después desde el detalle (punto 1).
- Alternativas: B, «¿Lo pagaste en cuotas?» en la pantalla de éxito de aprobar; C, A + B.

### 3 · Chip «1 cuota» al lado de «Yo» en Nuevo registro (opción A, idea de Jürgen afinada)

- **Dónde:** en la fila de «Yo» (`sharedButton`, arriba de la descripción), a su derecha.
- **Cuándo se ve:** gasto, cuenta elegida de tipo tarjeta de crédito (`CompraEnCuotasService.esTarjeta`), sin grupo ni
  persona elegidos en «Yo» y sin «Mi parte». Débito, efectivo, ingreso y transferencia: no aparece.
- **Qué hace:** abre un menú corto: 1 (al contado) · 3 · 6 · 12 · 24 · «Otro número…» (2–60, lo mismo que el
  `Stepper` del editor). El chip pasa a «6 cuotas», relleno como «Yo» con algo elegido.
- **Al guardar con más de una:** el gasto se guarda ya con esas cuotas, sin intereses y con la primera cuota por
  defecto (`CompraEnCuotasService.aplicar`), y encima se abre «Editar cuotas» (`.editar`) para la TEA y la primera
  cuota. Cancelar ahí no pierde nada: las cuotas elegidas ya están guardadas.
- **Cambiar de cuenta con cuotas elegidas:** si la nueva no es de crédito, el chip se va y vuelve a 1, con un aviso
  breve («Las cuotas solo van con tarjeta de crédito»).
- **Editar un registro guardado:** el chip enseña sus cuotas («6 cuotas») y tocarlo abre «Editar cuotas».
- Alternativas: B, el chip abre el formulario completo antes de guardar; C, sin chip, oferta en la pantalla de éxito.

### 4 · La primera cuota dice corte y día de pago (opción A)

- El selector «Primera cuota» enseña la **fecha del pago** («5 feb 2027»), no solo el mes.
- Debajo, **siempre** (también con intereses): «Entra en tu corte del 10 ene · la pagas el 5 feb.» El pie de la TEA va
  aparte, en la fila de la TEA.
- Con meses de gracia elegidos: «Entra en tu corte del 10 ene · con 1 mes de gracia, la pagas el 5 mar.»
- **Sin día de corte ni de pago:** «Tu tarjeta no tiene fechas. Contamos un mes desde la compra: 11 ene.» y un botón
  «Poner las fechas de la tarjeta» que abre el formulario de la cuenta.
- **Solo día de pago:** «La pagas el 5 ene. Sin día de corte, contamos desde el día siguiente a la compra.»
- El corte sale del mismo cálculo (`CreditCardStatementLogic.cycle` / `nextCycle`, el `statementDate` del ciclo cuyo
  `paymentDate` es la primera cuota): ni una regla nueva.
- Alternativas: B, línea de tiempo compra → corte → pago encima del selector; C, fila que abre una hoja con las cuatro
  próximas fechas.

## Accesibilidad y texto grande

- El chip lleva etiqueta «Cuotas», valor «6 cuotas» y pista «Elige en cuántas cuotas lo pagas»; toque de 44 pt.
- A texto de accesibilidad, «Yo» y el chip de cuotas pasan uno debajo del otro (`ViewThatFits`), nunca cortados.
- La frase del corte se lee entera con VoiceOver; nada depende del color.
- La fila Cuotas del detalle va por `AdaptiveRowStack`, como las demás.

## Fuera de este ticket

- Los escenarios de `2026-12-10-cuotas-escenarios-fuera-de-p04.md` (adelantar, devolver, cuota con otro monto,
  «cuota 3/10» del correo del banco…).
- Cuotas de un gasto de grupo.

## Cómo se sabe que está bien

- Unitarias de la frase del corte en los cuatro casos (con días, con gracia, solo pago, sin días) y su mutante en rojo.
- XCUITest (`YalaUITests/Cuotas24/`): el chip aparece con la Visa y no con débito; elegir 6 y guardar abre «Editar
  cuotas» y el registro queda con 6; la fila Cuotas del detalle se toca sin desplazar la hoja; el editor de la Bandeja
  tiene el chip con una tarjeta de crédito.
- Capturas en el iPhone SE y el Pro Max, claro y oscuro, texto normal y AX5.
- Revisor con checklist del gate (toca dinero y el formulario de registro).
