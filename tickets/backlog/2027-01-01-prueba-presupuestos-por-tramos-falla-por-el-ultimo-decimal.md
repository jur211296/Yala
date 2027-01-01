---
id: 2027-01-01-prueba-presupuestos-por-tramos-falla-por-el-ultimo-decimal
status: backlog
priority: low
area: "budgets"
created: 2027-01-01
updated: 2027-01-01
source: Suite unitaria completa de YAL-927 (1-ene-2027), 1 rojo de 21.433.
---
# La prueba de presupuestos por tramos falla a veces por el último decimal

`PresupuestosPorTramosTests`, «Los montos previstos son los mismos que calculados de una vez», compara dos predicciones con
`==`. El 1-ene-2027 cayó en «Mascotas y animales»: 919.1468250403819 frente a 919.1468250403818. La persona ve el mismo monto.

Falló en 2 de 2 corridas en la Mini (a las 4:20 y las 4:35), con otros presupuestos la segunda vez. El CI de `2.4` del mismo día
pasó. YAL-927 no toca la predicción y no edita esta prueba. Dueño: Frank; antes del 8-ene-2027, porque puede frenar un PR.

Inferido, sin medir: los dos caminos suman los mismos movimientos en distinto orden, y con `Double` cambia el último dígito.

## Qué hacer

Comparar `cierre`, `minimo` y `maximo` con una tolerancia de medio céntimo, y lo demás con `==`.
