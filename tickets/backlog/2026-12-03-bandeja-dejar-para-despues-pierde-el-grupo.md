---
id: 2026-12-03-bandeja-dejar-para-despues-pierde-el-grupo
status: backlog
priority: medium
area: inbox
created: 2026-12-03
updated: 2026-12-03
source: hallazgo h-4f168627b7 (cierre de la Bandeja, chip de grupo, 22-nov), fuera del lote A de 2.3.1 · card tablero-bandeja-dejar-para-despues-con-un-grupo-8ump
---

# Bandeja: «Dejar para después» con un grupo elegido no guarda el grupo

## El síntoma

En el editor de un borrador de la Bandeja eliges un grupo en el chip y tocas «Dejar para después». Al volver, el
borrador es un gasto personal: el grupo se perdió.

## Qué se midió (3-dic, `origin/2.3.1`)

`InboxDraftEditSheet.saveDraft()` guarda nota, monto, fecha, cuenta, categoría y etiquetas. El grupo elegido es solo
`@State` (`chosenGroupID`) e `InboxDraft` no tiene ningún campo donde guardarlo.

## Por qué no entró en el lote A

Guardarlo pide un campo nuevo en un `@Model` del store personal: campo nuevo de CloudKit (va en los cuatro `.ckdb` y se
despliega a Production antes de publicar, `swiftdata-cloudkit.md` L180) y columna nueva del canal de la nube (con su
`since`). Es una decisión de producto y de despliegue.

## Lo que hay que decidir (en la card)

- **A.** Campo nuevo con su despliegue: el borrador vuelve con su grupo.
- **B.** «Dejar para después» avisa de que el grupo no se guarda (o se apaga con un grupo elegido).
