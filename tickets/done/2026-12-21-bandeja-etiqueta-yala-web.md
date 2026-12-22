---
id: 2026-12-21-bandeja-etiqueta-yala-web
status: done
priority: medium
area: inbox
created: 2026-12-21
updated: 2026-12-21
card: YAL-31
source: encargo 2026-12-21-tanda-ios-bandeja-etiqueta-yala-web (decisión P4 del lote 1 de Yala web).
---

# Bandeja del iPhone: lo apuntado en Yala web, con su etiqueta «Yala web»

## Qué cambia para quien usa la app

- Un gasto apuntado en Yala web sale en la Bandeja con la etiqueta «Yala web» y un icono de globo. Antes decía
  «Automatización» con un engranaje.
- Lo que ya estaba en la Bandeja también cambia, sin hacer nada.
- El aviso del banco y las demás automatizaciones siguen igual.

## Cómo está hecho

- `DraftSourceType.yalaWeb` se **lee**, no se guarda: en disco sigue siendo `automation` con la evidencia «Yala web»
  (`resolve(raw:evidence:)` y `storedRaw`). Guardar un valor nuevo haría que un iPhone con una versión anterior dijera
  «Voz», y que Yala web y el conector no reconocieran lo suyo.
- El `case` va debajo de `isFromGroup`: `webapp/test/bandeja.test.ts` compara los de arriba, los que se guardan.

## Lo que queda fuera

- El conector de IA (`mcp/src/inboxTool.ts`) dice «Aviso del banco o automatización» de lo apuntado en la web.
