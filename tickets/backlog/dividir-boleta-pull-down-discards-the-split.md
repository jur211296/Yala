---
id: dividir-boleta-pull-down-discards-the-split
status: backlog
priority: medium
area: groups
created: 2026-11-29
updated: 2026-11-29
---
# Deslizar hacia abajo en la revisión de «Dividir una boleta» cierra la hoja sin preguntar

Hallazgo del encargo «Dividir una boleta: Personalizado y voz» (29-nov-2026), medido en el simulador con XCUITest: en
«Revisa el reparto», con la lista arriba del todo, un deslizamiento rápido hacia abajo cierra la hoja entera y se
pierden los nombres, la lectura de la foto (que ya gastó un recibo del día) y lo editado. La hoja solo impide cerrarse
mientras lee o mientras edita el borrador de mi parte (`DividirBoletaFlowView.interactiveDismissDisabled`).

## Propuesta

Molde de «Nuevo gasto» de Grupos (`onSheetDismissAttempt`): con una lectura hecha o algo editado, preguntar
«¿Descartar este reparto?» antes de cerrar.
