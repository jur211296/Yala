Yala
# Cuotas: pasar a cuotas una parte del saldo inicial de la tarjeta
card: YAL-399
toca: Yala/Services/InitialBalanceService.swift, Yala/App/Views/Accounts/AccountLineBalanceEditor.swift, Yala/App/Views/Accounts/AccountLineSheets.swift, Yala/App/Logic/Cuotas24/SaldoInicialEnCuotas/, Yala/App/Views/Planning/Cuotas24/SaldoInicialEnCuotas/, Yala/Utils/L10n+SaldoInicialCuotas.swift, Yala/Resources/*.lproj/Localizable.strings, YalaTests/Cuotas24/SaldoInicialEnCuotas/, tickets/done/2026-12-11-cuotas-saldo-inicial.md
cierre: cierra-sola
esfuerzo: high

## Qué hacer (punto 4 del ticket, solo la parte del saldo inicial; Jürgen pidió el 11-dic encolarlo con lo recomendado)
- Hoy, si la tarjeta ya traía compras en cuotas al crearse en Yala, su saldo inicial se factura entero y no se puede pasar a cuotas (medido en `saldoInicialQueTraiaCuotas_yalaLoFacturaEntero`).
- Desde donde hoy se ve o edita el saldo inicial de una tarjeta de crédito, «Pasar a cuotas una parte»: «¿Cuánto de esto va en cuotas?» → monto, cuotas que quedan, monto de cada cuota (calculado y editable) y próxima cuota. Se guarda como una compra en cuotas (reusa el modelo de cuotas existente; si hace falta un campo, aditivo y opcional) y el saldo inicial baja en ese monto, de forma que lo que debes no cambia. Se puede repetir para varias compras y deshacer.
- Es un ajuste de saldo: cuida que la deuda total, el uso de línea y el corte sigan cuadrando (tests con el banco escrito aparte de `CorteCuadra`). Si toca el esquema de iCloud, solo Development y anótalo.
- Nota de cierre: `tickets/done/2026-12-11-cuotas-saldo-inicial.md`.

## Contexto común
- Ticket: `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md`; diagnóstico y tests en `tickets/done/2026-12-11-corte-cuadra-con-cuotas.md` y `YalaTests/Cuotas24/CorteCuadra/`. Maquetas: `docs/propuestas/2026-12-11-cuotas-en-la-tarjeta/index.html` (https://claude.ai/artifact/T5V9xUKzJw3Nmh15J1Ms8e). Si el PR #1447 (rama `encargo/2026-12-11-cuotas-en-la-tarjeta-y-corte`) aún no entró en `origin/2.4`, lee de esa rama el ticket y los tests, pero no lo esperes: tus tests van en tu subcarpeta.
- Jürgen eligió el 11-dic: pregunta A, opción A (tres partes en la tarjeta); pregunta B, opción B (reusar Planificación › Cuotas; «En cuotas ›» de la tarjeta la abre con esa tarjeta elegida); pregunta C, opción B (solo desde el detalle del gasto, con «Ya iba en cuotas en el banco / La paso ahora»). La lista de compras grandes desde la tarjeta queda fuera. El saldo inicial con cuotas y las cuotas con intereses van cada uno en su propia pieza: haz solo la tuya.
- No toques el backlog del ticket salvo para anotar lo hecho en tu sección; la nota de cierre va en done con el nombre indicado y enlaza tu card.

## Reglas
- Base `origin/2.4`. Compila una vez y corre solo los tests filtrados de lo tuyo sin recompilar. Los tests de `YalaTests/Cuotas24/CorteCuadra/` tienen que seguir verdes.
- Simulador con Yala Dev (`test@yala-app.pe`; no pidas ni busques su contraseña). Permiso para un segundo simulador. No uses el iPhone 14 ni el iPhone personal de Jürgen. No toques datos reales de Jürgen.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales.
- Revisión con la checklist de confiabilidad (cálculos financieros). Accesibilidad según el ticket (texto grande y VoiceOver).
- Commits y PR sin firma de IA. Rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra sin esperar el CI ni otros PR.
- Entregable visual: artifact de Claude con capturas antes y después (nunca Markdown ni PDF como entregable).
- Si pasas de 5 compactaciones, cierra con PR parcial y deja encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, modo semi; se discuten en el PR)

1. **Qué es «la parte en cuotas».** Un `TransactionItem` de la misma tarjeta con `balanceAdjustmentType = "adjustment"`
   (ajuste de saldo: no cuenta como gasto en ningún total), la fecha del saldo inicial, nota «Saldo inicial en cuotas»
   y las cuotas en los campos que ya existen (`installmentCount`, `installmentFirstDueDate`, sin TEA). Sin campo nuevo ni
   cambio de esquema (ni iCloud ni Modo Nube). Ningún ajuste normal lleva cuotas, así que «ajuste + cuotas» es la marca.
   Descartado: un tipo nuevo (`initial_balance_installments`): 221 lecturas de `balanceAdjustmentType`, el import/export
   CSV y los teléfonos con la versión anterior lo tratarían distinto.
2. **El saldo inicial baja en el monto, al céntimo**: saldo inicial + partes = lo de antes. Se edita en sitio (misma
   identidad de sync), no se borra y recrea.
3. **Dónde se ofrece.** En el detalle del registro «Saldo inicial» de una tarjeta que debe algo: fila «Cuotas · Pasar a
   cuotas una parte ›» (mismo sitio y forma que «Pasar a cuotas» de un gasto: Jürgen eligió «desde el detalle»). En el
   detalle de una parte, la fila abre su edición. En Planificación › Cuotas la parte sale como una compra más; su
   «Editar» y «Quitar» abren lo de la parte (editar / «Devolver al saldo inicial»), no el editor de compras, que
   calcularía la primera cuota desde la fecha del saldo inicial. Toca dos ficheros fuera del `toca:`
   (`TransactionDetailSheet.swift`, `CompraEnCuotasDetailView.swift`); nadie más los tiene abiertos (turno_merge ver).
   El formulario de la cuenta no se toca: edita el saldo de hoy, no el inicial.
4. **El formulario**: monto («¿Cuánto de esto va en cuotas?», lo que falta pagar contando la próxima cuota), cuotas que
   quedan (1-60), monto de cada cuota (calculado; si se cambia, el monto pasa a cuota × cuotas) y próxima cuota (el pago
   abierto de la tarjeta y los 11 siguientes; sin día de pago, fecha a mano). Debajo, «Así queda»: saldo inicial, en
   cuotas y lo que debes (no cambia). Tope: lo que debe el saldo inicial.
5. **Repetir y deshacer**: se pueden pasar varias partes; cada una se edita o se devuelve al saldo inicial («Devolver al
   saldo inicial» borra la parte y suma su monto al saldo inicial). Si el saldo inicial ya no existe, la parte pasa a ser
   el saldo inicial.
6. **Fechas**: cuando el saldo inicial cambia de fecha (`setInitialBalance`, `updateInitialBalanceDateIfNeeded`), sus
   partes se mueven con él.
7. **Textos**: tabla propia `SaldoInicialCuotas.strings` en los 16 idiomas en vez de `Localizable.strings` (el PR de la
   tarjeta en tres partes edita `Localizable.strings` de los 16 a la vez: así no chocan).
8. **Intereses**: fuera (va en su propia pieza). La parte va sin TEA.
