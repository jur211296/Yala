---
name: escapes-diciembre-espera-visto
description: Revisión de escapes del 4-dic-2026 — 4 propuestas (ítem E, pruebas A y F, aviso Origen) esperan el sí/no de Jürgen en la db del artifact; leerla antes de la revisión de enero.
metadata:
  type: project
  indice: estado-del-trabajo
  titulo: "Escapes de diciembre: propuestas esperan visto"
---

La revisión de escapes de diciembre (4-dic-2026) dejó cuatro propuestas sin aplicar: el ítem E (guardado de Grupos que
falla, sin pedir rollback a ciegas), la prueba A (lecturas enteras de movimientos, ya pedida en noviembre como F), la
prueba F (D1 sin reintento en el gateway) y el aviso de `Origen:` en el CI. Jürgen las vota en la colección
`decisiones` del artifact `24db2629-e41a-47f5-b643-460718962419` (https://claude.ai/artifact/5Yy3UnS1fLAaZyuBH9nx6t).

**Why:** ningún ítem entra al YAML sin su visto; la prueba A ya se quedó sin construir un mes entero porque nadie la
encargó tras la revisión de noviembre.

**How to apply:** al abrir la revisión de enero (o antes, si pregunta), `db_list` de `decisiones` en ese slug; lo que
diga «sí» se encarga como lote aparte. Relacionado: [[propuestas-como-artifact-visual]].
