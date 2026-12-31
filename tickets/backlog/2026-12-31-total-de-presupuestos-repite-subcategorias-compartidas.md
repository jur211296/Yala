---
id: 2026-12-31-total-de-presupuestos-repite-subcategorias-compartidas
status: backlog
priority: low
area: "app, budgets"
created: 2026-12-31
updated: 2026-12-31
source: Revisión de YAL-889 (total entre todos los presupuestos).
toca:
  - Yala/App/Logic/Paridad4PresupuestosMetas/TotalDePresupuestos.swift
  - webapp/src/client/app/PresupuestoDetalle.tsx
---
# El total de presupuestos cuenta dos veces una subcategoría que está en dos presupuestos

**Qué le pasa a la persona.** Tiene «Comida» (Mercado y Delivery) y «Delivery» (solo Delivery). Gasta S/ 100 en Delivery y la
tarjeta de arriba suma S/ 200 gastados. Cada fila está bien; el total, no.

**Dónde.** En el iPhone (`TotalDePresupuestos.de`) y en Yala web (`totalDePresupuestos`), con la misma condición: solo miran
que cada presupuesto elija subcategorías, no que no se repitan entre ellos.

**Qué decidir.** Esconder el total si dos presupuestos comparten una subcategoría (recomendado: ya se esconde cuando uno
cuenta todo el gasto), o contar cada registro una sola vez. El cambio va en los dos lados a la vez.

**Prueba de cierre.** El ejemplo de arriba no enseña un total de S/ 200 gastados, ni en la app ni en la web.
