---
id: new-record-drafts-banner-says-abrir-inbox
status: done
priority: low
area: "nuevo-registro, l10n"
created: 2026-10-14
updated: 2026-12-31
source: "auditoría UX 2.2 · lote 4 (voz, foto, compartir y la Bandeja), 2026-10-14; encontrado fuera del lote"
---

# «Nuevo registro» dice «Abrir Inbox» en español

`inbox.openInbox` vale «Abrir Inbox» en es-419 (y sus copias), y lo usa `NewTransactionView`. En el resto de la app
es «Bandeja de entrada». Leído en el `.strings` y en `NewTransactionView.swift`; no se vio en pantalla (es del lote 2).
Mirar las demás lenguas al arreglarlo. Si se decide L4-4 (vocabulario de la Bandeja), va con ella.

## Cierre (2026-12-31, YAL-938)

El botón dice «Abrir Bandeja» en es, es-419 y es-AR; es-ES ya decía «Abrir bandeja». En español ya no queda ningún
texto de la app que llame a la pantalla «Inbox» ni «Bandeja de entrada». Lo fija `webapp/test/paridad3-bandeja/textos.test.ts`.
En los demás idiomas el botón usa el nombre que la pantalla tiene en ese idioma y no se tocó.
