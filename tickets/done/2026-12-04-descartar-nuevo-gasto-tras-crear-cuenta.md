---
id: 2026-12-04-descartar-nuevo-gasto-tras-crear-cuenta
status: done
priority: medium
area: "groups, new-record, forms"
created: 2026-12-04
updated: 2026-12-04
card: tablero-pulido-2-3-1-favorito-marcado-al-cerrar-xrcy
source: "encargo pulido 2.3.1 (barrido de QA de 2.3.1)"
---

# «Nuevo gasto» pregunta «¿Descartar?» sin haber cambiado nada, tras crear una cuenta desde su hoja

## Hecho cuando

Sin cambios, cerrar la hoja no pregunta aunque haya creado una cuenta. Con cambios, sigue preguntando. Un test por caso.

## Resolución

La hoja de cuentas avisa de la cuenta creada antes de ponerla (`AccountSelectorSheet.onCreatedAccount`). El formulario la pone y, si hasta entonces nada había cambiado, la mete en su foto de partida (`GroupFormDiscardLogic.baselineAfterCreatedAccount`). Vale para «Nuevo gasto» de Grupos y para las tres hojas de cuenta de «Nuevo registro», también con la foto del borrador. Elegir una cuenta que ya existía sigue contando como cambio. Prueba: `YalaTests/Pulido231Hallazgos/DescartarTrasCrearCuentaTests`.
