---
id: 2026-12-16-web-app-bandeja-completa
status: backlog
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
