---
id: 2026-12-31-sugerido-ia-con-el-pendiente
status: done
priority: medium
area: "inbox, sync, web"
created: 2026-12-31
updated: 2026-12-31
source: YAL-937, primera de dos piezas de la Bandeja; decisión de Jürgen del 30-dic-2026.
---
# Guardar «Sugerido por Yala IA» junto con el pendiente de la Bandeja

La marca viajaba en una preferencia con sitio para 50: con más pendientes, los más antiguos la perdían en la web y en los
otros iPhone. Ahora va en el propio pendiente.

## Lo que hereda la siguiente pieza (`bandeja-conecta-tu-ia`)

- App: `InboxDraft.aiSuggestionRaw`. Nube: `inbox_drafts.ai_suggestion_raw` (manifest v21). iCloud: `CD_aiSuggestionRaw`.
- Formato: «cuenta:subcategoría», con sus `shortcutID`; un lado vacío es «no la propuso»; `nil`, la IA no propuso nada.
- No se borra al corregir: la marca se enseña solo mientras lo propuesto siga puesto. En la app decide
  `AvisoBancoSugeridos.enseña(en:)`; en la web, `sugerido` ya viene en cada pendiente de `/api/bandeja`.
- La preferencia `bandejaSugeridosIA` sigue como respaldo, para iPhone sin actualizar y mientras no esté el SQL.

## Resolución

Terminado el 2026-12-31. Pruebas: `YalaTests/BandejaSugeridoIA/`, `webapp/test/paridad3-bandeja/worker.test.ts` y
`webapp/test/bandeja-sugerido-ia/sql/correr.sh`.

**Falta desplegar (Dan), en `docs/RUNBOOK-staging-ddl.md`, «bandeja_2_4»:** SQL → gateway → app → web, y el esquema de iCloud
(`CD_aiSuggestionRaw`) a Production antes de subir a TestFlight; `scripts/asc-preflight.sh` lo frena mientras falte.

Sin probar: dos iPhones reales y la web contra staging, que necesitan ese despliegue.
