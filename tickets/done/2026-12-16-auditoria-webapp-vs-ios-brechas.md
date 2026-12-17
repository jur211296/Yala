---
id: 2026-12-16-auditoria-webapp-vs-ios-brechas
status: done
priority: high
area: web
created: 2026-12-16
updated: 2026-12-16
source: encargo 2026-12-16-auditoria-webapp-vs-ios-brechas (card YAL-526)
---
# Auditoría de Yala web contra la app de iOS: huecos y lotes para encolar

De 160 pantallas y flujos de la app 2.4, la web tiene 20 completos, 26 a medias, 90 que faltan y 19 rotos; 5 solo
tienen sentido en el iPhone. Lo que falta queda en 23 lotes de solo lectura, en orden de impacto, dentro de `webapp/`.

- Lista para encolar: `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md`.
- Mapa visual con capturas: `docs/web-app/auditoria-2026-12-16/index.html` y https://claude.ai/artifact/4vb4QGzUfa8jZBgG8i6HSc.

## Decisiones de Jürgen (16-dic-2026)

- 20:13 · Esta noche se trabaja a dos carriles. En el de iOS, el barrido y la subida del build 5 de la 2.4 esperan el CI y
  los merges que hagan falta (excepción suya a la regla de no esperar). No cambia nada de este ticket.
- 20:14 · Auditar la web por completo contra la app; Frank encola los lotes de la web en el segundo carril.

## Asumido sin preguntar

- Los lotes son de lectura. Registrar y editar desde la web sigue en la 3.0, como dice el plan aprobado.
- Los cálculos que falten se portan dentro de `webapp/`, porque `shared-core/` queda fuera del `toca:`.
- Los archivos nuevos de cada lote (textos por área, rutas por área) siguen la base que crea el lote 1.

## Qué quedó fuera

Cuentas reales, el staging por dentro y compilar la app. Las cifras de metas y préstamos se vieron en el código, sin
reproducirlas con datos: tienen card propia.
