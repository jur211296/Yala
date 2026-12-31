---
name: artifact-es-de-la-cuenta-de-su-maquina
description: Un artifact creado en la Max da «not found» desde la Mini (cuentas de Claude distintas); antes de un encargo que lo actualiza, lánzalo en la máquina que lo creó o prevé la publicación aparte.
metadata:
  type: reference
  indice: raiz
  titulo: "Un artifact es de la máquina que lo creó"
---

Medido el 2026-12-31 (maqueta del drill-through, YAL-895): `get_artifact` y `db_list` responden «not found» desde la Mini para
un artifact hecho en la Max. No está borrado: es de la otra cuenta. Tampoco se leen sus votos.

**Por qué importa:** la sesión construye todo y al final no puede publicar. Un enlace nuevo pierde los votos, y Jürgen no lo quiere.
**Cómo aplicarlo:** al empezar un encargo sobre un artifact existente, pruébalo con `get_artifact` antes de construir. Si no se ve,
publica una sesión corta por SSH en la otra máquina, solo si allí no corre otra de Yala ni de marketing; si está ocupada, los
archivos van listos en el PR y se anota que falta publicar. Relacionada: [[prototipo-bienvenida-2-3-en-la-max]].
