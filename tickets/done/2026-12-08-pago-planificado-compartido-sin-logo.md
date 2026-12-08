---
id: 2026-12-08-pago-planificado-compartido-sin-logo
status: done
priority: medium
area: planning
created: 2026-12-08
updated: 2026-12-08
card: tablero-pago-planificado-compartido-poner-logo-y-vjz3
source: "Jürgen, 8-dic-2026 06:16 Lima (captura de «Editar pago planificado» de «Internet», compartido con «Jurpi ❤️»)"
---

# Un pago planificado compartido no tenía dónde poner logo

## El síntoma, en lenguaje de usuario

En «Editar pago planificado», un pago COMPARTIDO (ejemplo: «Internet», 89.00 PEN, BCP Crédito, Servicios del hogar,
mensual, grupo «Jurpi ❤️», «Entre 2 · Iguales») no tenía la fila «Logo». El asistente de «Nuevo pago planificado»
tampoco pedía logo, ni para pagos personales.

## Lo medido (8-dic-2026, sobre `origin/2.4`)

- `ScheduledPaymentEditorView.showsLogoRow` era `!isGroupExpense` («Un gasto de grupo no lleva logo»): la fila se
  escondía en todo pago compartido.
- Además, al guardar, `ScheduledPaymentEditorViewModel.logoEdit` devolvía `.some(nil)` para un gasto de grupo: borraba
  el logo del pago a propósito. Esconder la fila no bastaba; sin quitar esa rama, el logo elegido se perdía al guardar.
- El logo NO viaja al grupo: ninguna ruta de Grupos lee `brandLogoID`, `customLogoData` ni `customLogoRef` (solo el
  pago planificado y la sincronización del propio pago de la persona). Es del pago de la persona; los demás miembros
  no lo ven.
- El asistente (`AsistentePagoPlanificado/`) no tenía paso ni fila de logo.

## Qué se hizo

- Formulario: la fila «Logo» sale siempre, también en pagos compartidos, con el mismo `MerchantLogoPickerSheet`
  (banco de logos, «Automático», «Ninguno» y logo propio). `logoEdit` ya no borra el logo de un pago de grupo (salida
  del `toca:` aprobada por Jürgen, opción A, junto con la línea de `PagoLogoPropioSyncTests` que fijaba lo contrario).
- Asistente: fila «Logo» opcional en el resumen final, debajo de «Nombre», con el logo que propone el nombre ya puesto
  («Automático: …»). No es un paso nuevo. Lo elegido viaja en `ScheduledPaymentWizardExtras` al guardar y a «Usar
  formulario».
- El valor de la fila sale de una sola regla para los dos (`MerchantLogoRowValue`).
- Sin textos nuevos: la fila reusa «Logo», «Automático: …», «Ninguno» y «Tu foto» del formulario.

## Pruebas

- `YalaTests/ArreglosChicos24/LogoPagoCompartidoTests` (6 casos), con mutantes: quitar el logo del creador del
  asistente y devolver la rama de `logoEdit` los ponen en rojo.
- `YalaUITests/ArreglosChicos24/ArreglosChicos24UITests` (formulario y resumen del asistente de «Internet» compartido
  con «Jurpi»): en `origin/2.4` caen las dos («no tiene la fila Logo»); con el arreglo, pasan.
- Capturas antes y después: `capturas/2026-12-08-arreglos-chicos-2-4/`.
