---
id: 2027-01-01-prueba-de-prediccion-compara-decimales-exactos
status: done
priority: medium
area: "budgets, tests"
created: 2027-01-01
updated: 2027-01-01
source: Gate del arreglo de conflictos del PR 1828.
toca:
  - YalaTests/RendimientoArreglosAlta/PresupuestosPorTramosTests.swift
---
# La prueba de la predicción de presupuestos falla por el último decimal

**Qué le pasa a la persona.** Nada: las dos cifras son la misma en pantalla. Le pasa al gate, que sale en rojo sin que el cambio tenga culpa.

**Dónde.** `prediccion_igualQueDeUnaVez` (YAL-912) compara con `==` dos predicciones en `Double`. Medido el 1-ene-2027 en la Max: cierre
840.5391171827872 frente a 840.5391171827873. Falla en las tres corridas de esta rama y también en `2.4` sin ella (`5a9b7da28`); en el CI
del mismo día pasó. Inferido, sin medir: las dos lecturas traen los movimientos en otro orden y la suma redondea distinto.

**Prueba de cierre.** La prueba compara cierre, mínimo y máximo con una tolerancia (0,000001) y lo demás exacto, y pasa diez veces seguidas.

## Cierre (2027-01-01)

Es el mismo fallo que `2027-01-01-prueba-montos-previstos-intermitente.md`, apuntado por otra sesión el mismo día. Resuelto allí, con 0,005.
