---
id: 2026-12-16-web-app-bandeja-completa
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-17
source: encargo 2026-12-17-web-app-bandeja-completa (lote 14 de 23 de la auditoría de Yala web contra la app, YAL-541)
---
# Yala web: la Bandeja dice de dónde viene cada gasto y qué le falta

Lote 14 de los 23 de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`. La Bandeja de la web llamaba
«Manual» a todo lo que no conocía (lo apuntado por tu IA, lo del estado de cuenta), no tenía filtros, ordenaba por
llegada y solo decía «Falta completar en el iPhone».

## Qué se pide

- Los orígenes que faltan: tu IA (con su nombre) y el estado de cuenta. Un origen desconocido nunca se llama «Manual».
- Filtros Pendientes, De tu IA y Archivados; secciones por el día del gasto, como en la app.
- Qué le falta exactamente a cada uno: cuenta, categoría, monto o fecha.
- El detalle de un pendiente en lectura: evidencia, confianza, etiquetas y, si es de un grupo, el grupo y quién lo
  registró.
- Marcar los unidos y los posibles duplicados.
- El SQL `web5_01_bandeja_columnas.sql` con su marcha atrás. Nunca el texto crudo. Lo aplica Dan.
- Sin ese permiso, la Bandeja carga con las columnas de hoy.

## Paso 0

En el encargo (`encargos/lanzados/2026-12-17-web-app-bandeja-completa.md`), sección «Paso 0 — decisiones» (1 a 13).

## Qué se hizo

- **Lectura** (`webapp/src/worker/lecturas/bandeja.ts`): origen de cada pendiente portado de `InboxDraftSourceName`
  (tu IA con su nombre exacto, estado de cuenta, aviso del banco, la web); un origen desconocido es «Automatización».
  Qué falta (`needs_user_input` + monto + fecha), día del gasto en la zona del usuario, unidos y «Ya registrado» con la
  regla de `InboxDuplicateCheck`. Ruta nueva `/api/bandeja/archivados` (`isShownInArchive`, tope 200).
- **Sin permiso**: si la nube no deja leer las columnas nuevas, relee con las de `web1_01`; la vista de unidos y los
  registros son opcionales.
- **Pantalla** (`Bandeja.tsx`, `BandejaDetalle.tsx`, `bandeja.css`): filtros Pendientes / De tu IA / Archivados,
  secciones por día, «Falta: …», «Llegó por …», «Ya registrado el …», y el detalle en lectura dentro de la hoja.
- Textos en `webapp/src/client/i18n/areas/bandeja.ts`, 16 idiomas, de los `.lproj` de la app; 5 son de la web.
- **SQL** `web5_01_bandeja_columnas.sql` y su marcha atrás: 13 columnas más y la vista `inbox_draft_joins`, que de cada
  fuente unida da tipo, evidencia y si traía importe. `join_record_raw` no se concede. No se aplicó.

## Cómo se comprobó

- `npm run typecheck`, `npm test` (931, 17 nuevas en `test/bandeja.test.ts`) y `npx vite build`, en verde.
- La lista de orígenes se compara con el enum `DraftSourceType.swift` y con las etiquetas de los 16 idiomas; «Ya
  registrado» repite los casos de `InboxDuplicateCheckTests`; contra la nube falsa, con y sin el permiso de `web5_01`.
- Capturas del servidor de ejemplo en claro y oscuro a 390, 820 y 1280 px.

## Quedó fuera

- Aplicar `web5_01` y desplegar el Worker: es de Dan.
- «Ya registrado» para Apple Pay y el correo del banco (la web no lee `approved_transaction_ref`) y «¿Es el mismo
  gasto?» entre dos pendientes.
