---
id: 2026-12-17-web-app-escritura-directa-3-bandeja
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-17
card: YAL-575
source: encargo 2026-12-17-web-app-escritura-directa-3-bandeja (parte 3 de 9 de la escritura directa en Yala web)
---
# Yala web, escritura directa 3/9: aprobar, editar y descartar en la Bandeja

Desde la Bandeja web cualquier pendiente (correo del banco, Apple Pay, voz, foto, tu IA…) se revisa, se corrige, se
aprueba directo a Registros o se descarta, sin abrir el iPhone. Al aprobar sale de pendientes y los saldos y contadores
se recargan al momento.

## Qué quedó

- **Worker** (`webapp/src/worker/escrituraBandeja.ts`, registrado en `rutasEscritura.ts`): `POST /api/bandeja/aprobar`,
  `/editar` y `/descartar`, sobre `web_approve_inbox_draft`, `web_update_inbox_draft` y `web_discard_inbox_draft`.
  Aprobar sigue a `DraftService.approveDraftCore`: cuenta, importe y subcategoría obligatorios; divisa de la cuenta;
  ningún día futuro; si el día no cambia, el instante del borrador; nota y etiquetas del borrador si la página no manda
  otras; grupo `money` con la tasa del día. Antes de aprobar guarda las copias para pintar (`cacheDisplayValues`), que
  Archivados necesita para enseñarlo. Editar manda solo lo que cambió y quita de «Falta» lo ya completo.
- **Página**: el detalle de un pendiente es un formulario (Gasto/Ingreso, monto, cuenta, categoría con el selector de
  «Nuevo registro», fecha, descripción) con «Aprobar», «Guardar cambios» y «Descartar» con segundo toque. La nota de
  cabecera ya no dice que se aprueba en el iPhone.
- **Límites a propósito**: los borradores de un grupo, los de un pago programado y marcarlo como transferencia siguen en
  el iPhone (la web responde «Este cambio no se puede hacer desde la web» o pide otra categoría). La web no aprende el
  comercio al aprobar (`MerchantMemoryService`).
- **Pruebas**: `webapp/test/escritura-personal/bandeja-escritura.test.ts` (10) y la de rutas de `base.test.ts`.

## Pendiente fuera de este ticket

- Aplicar `webapp/supabase/web6_01_escritura_personal.sql` y desplegar el Worker (Dan). Hasta entonces aprobar responde
  «Guardar desde la web todavía no está activado».
- Aprobar son dos llamadas (copias para pintar y aprobación): si la segunda falla, el borrador queda pendiente con lo
  corregido, que es inofensivo. Una sola función SQL lo haría atómico.
