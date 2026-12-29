---
id: 2026-12-29-presupuestos-regla-en-conector-y-yala-ia
status: backlog
priority: medium
area: "mcp, ai, budgets"
created: 2026-12-29
updated: 2026-12-29
source: Encontrado al igualar los presupuestos de la web (YAL-826).
toca:
  - shared-core/src/toolCore.ts
  - webapp/src/worker/lecturas/limitePorRegla.ts
  - mcp/test/
---
# El conector y Yala IA dicen otro límite si el presupuesto sigue una regla

**Qué pasa.** Un presupuesto «Según lo que ganas» o «Según lo que gastas» sale bien en el iPhone y en Yala web. El conector
(`estado_presupuestos`) y Yala IA con la cuenta en la nube siguen usando el monto escrito a mano.

**Ejemplo.** 20 % de S/ 5,250 = S/ 1,050, monto escrito S/ 800 y S/ 900 gastados: la app y la web dicen «Te quedan S/ 150»; el
conector dice que se pasó por S/ 100.

**Arreglo.** Llevar al núcleo la lectura de la regla (`limitePorRegla.ts` y la detección de ingresos fijos de `flujoCalculo.ts`, hoy en
`webapp/`) y usarla en `estado_presupuestos`. Cambia las consultas del conector: hay que regenerar `shared-core-parity.json`.

**Medido.** Leído en el código el 2026-12-29: `COLUMNS.budgets` no pide `limit_rule`.
