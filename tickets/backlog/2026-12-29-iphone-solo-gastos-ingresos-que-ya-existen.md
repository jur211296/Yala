---
id: 2026-12-29-iphone-solo-gastos-ingresos-que-ya-existen
status: backlog
priority: medium
area: "inbox, transactions, accounts, settings"
created: 2026-12-29
updated: 2026-12-29
source: Encontrado al llevar «Solo gastos» a la web (YAL-831).
toca:
  - Yala/App/Views/Inbox/InboxDraftEditSheet.swift
  - Yala/App/Views/Transactions/NewTransactionView.swift
  - Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift
---
# iPhone: con «Solo gastos», un ingreso que ya existe pasa a gasto al abrirlo

**Qué le pasa a la persona.** Con «Solo gastos» encendido, abre en la Bandeja un abono del banco y lo guarda: queda como
gasto, sin aviso. Su sueldo cuenta como gasto en el Panel y en Estadísticas. Leído en el código, sin reproducirlo en un iPhone.

**Dónde.**

- `InboxDraftEditSheet.swift:1563`: al cargar el pendiente, `isExpense = true` aunque el importe sea positivo.
- `NewTransactionView.swift:874`: al abrir un registro para editarlo, `transactionType = .expense` también si ya era un ingreso.
- `AccountDetailSheet.swift`: «Últimos registros» de la cuenta enseña ingresos y transferencias con el modo encendido, aunque
  Ajustes dice que se ocultan en toda la app. Es también una forma de abrir un ingreso y editarlo.

**Qué hace la web desde YAL-831** (opción A, contestada por el bot el 29-dic-2026): lo nuevo nace como gasto; lo que ya existe
conserva su tipo y su «+», y el selector no sale. «Últimos registros» de la cuenta enseña solo gastos.

**Arreglo.** Lo mismo en el iPhone: forzar gasto solo en lo nuevo, y filtrar los últimos registros de la cuenta.

## Cómo se sabe que está listo

Con «Solo gastos», un pendiente de +S/ 1,500 abierto y guardado queda como ingreso, y un registro de ingreso editado sigue
siéndolo. Una prueba fija los dos casos. La ficha de una cuenta con un sueldo este mes no lo enseña en «Últimos registros».
