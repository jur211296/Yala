---
id: 2026-12-29-sugerencia-de-limite-con-regla-no-cambia-nada
status: backlog
priority: low
area: "budgets"
created: 2026-12-29
updated: 2026-12-29
source: Encontrado al igualar los presupuestos de la web (YAL-826).
toca:
  - Yala/App/Logic/PresupuestosIA/PresupuestosIADatos.swift
  - Yala/App/Views/Planning/PresupuestosIA/SugerenciaPresupuestoTarjeta.swift
---
# En el iPhone, «Usar S/ X» no cambia el límite de un presupuesto con regla

**Qué pasa.** La tarjeta «Te propongo S/ X» también sale en un presupuesto «Según lo que ganas» o «Según lo que gastas». «Usar» cambia
el monto escrito, que solo es el respaldo: el límite que se ve no se mueve, aunque diga «Listo: tu límite es S/ X».

**Dónde.** `PresupuestosIADatos.ajuste` compara con `budget.limitAmount` y no mira `limitRule`; `AplicarSugerencia.usar` escribe
`limitAmount`.

**Arreglo propuesto.** No proponer un ajuste si el presupuesto sigue una regla, como ya hace la web.

**Medido.** Leído en el código el 2026-12-29; no se reprodujo en el teléfono.
