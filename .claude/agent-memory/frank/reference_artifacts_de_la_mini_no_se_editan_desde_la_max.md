---
name: artifacts-de-la-mini-no-se-editan-desde-la-max
description: Un artifact publicado desde la Mini no se republica desde la Max (403 «not a writer»); se lee y su base se lista, pero toca URL nueva
metadata:
  type: reference
  indice: entorno
  titulo: Artifacts de la Mini, solo lectura desde la Max
---

Medido el 2026-12-06 con la guía de novedades: `get_artifact`, `list_files` y `db_list` funcionan sobre el artifact
de la Mini, pero `publish_files` da `authorize_upload failed (HTTP 403): not a writer` (`owned_by_user: false`).

**How to apply:** si hay que actualizar un artifact de la otra máquina, publicar uno nuevo, declarar sus capacidades
(`db`, `user`) si la página las usa, copiar la base por id con `db_write` y anotar la URL vieja donde se registre.
Un artifact público se puede leer entero sin cuenta con Chrome y CDP (ver `docs/guias/novedades-2-3/extraer_capturas.mjs`).
