---
id: 2026-12-04-saldo-inicial-grupos-reemplazo-al-guardar
status: done
priority: medium
area: "groups, forms"
created: 2026-12-04
updated: 2026-12-28
source: "encargo pulido 2.3.1"
---

# «Saldo inicial» de Grupos: el aviso de reemplazo se decide al abrir, no al guardar

Misma carrera que «Anotar deuda» de Yala IA (arreglada en el pulido 2.3.1): si lo que el saldo inicial reemplaza cambia con el formulario abierto, se guarda sin volver a enseñarlo. Vive en `GroupOpeningBalanceFormView` (`askBeforeReplacing` / `presentReplaceConfirmation`), no en `InitialBalanceService`, que es el saldo inicial de las cuentas.

## Hecho cuando

Al guardar se vuelve a consultar con el molde de `ChatGuidedReplaceGate`: si hay algo nuevo, se enseña y se pide confirmar; si la consulta falla, error y no se guarda.

## Resolución (2026-12-28, YAL-791)

Al tocar «Reemplazar» el formulario vuelve a consultar, al añadir y al editar, y pasa por `ChatGuidedReplaceGate`: algo que
la persona no vio se enseña y se pregunta otra vez; si la consulta falla, sale el error y no se guarda. Pruebas con un saldo
que llega entre medias en `YalaTests/LotePanelTextoGrande/SaldoInicialReconsultaTests`.
