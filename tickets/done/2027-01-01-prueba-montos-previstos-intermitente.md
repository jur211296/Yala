---
id: 2027-01-01-prueba-montos-previstos-intermitente
status: done
priority: high
area: "testing, planning"
created: 2027-01-01
updated: 2027-01-01
owner: frank
source: Gate del PR 1823 (YAL-887), al rebasarlo sobre `21133a744`.
toca: YalaTests/RendimientoArreglosAlta/PresupuestosPorTramosTests.swift
---
# La prueba «Los montos previstos son los mismos que calculados de una vez» cae a ratos

**Qué pasa.** `PresupuestosPorTramosTests.prediccion_igualQueDeUnaVez` (YAL-912) falló 3 de 4 corridas el 1-ene-2027 en la Max,
con la app de `origin/2.4` en `21133a744` más el PR 1823, que no toca ese cálculo. Puede poner en rojo el CI de cualquier PR.

**Medido.** Las dos cifras son la misma salvo el último decimal del `Double`: cierre 1437.302396534499 frente a
1437.3023965344992. La persona no lo ve nunca.

**Causa (leída en el código, sin probar el arreglo).** La línea 69 compara con `==` dos predicciones sumadas en distinto orden: la
lectura «de antes» y la de por tramos son `FetchDescriptor` sin `sortBy`, y sumar `Double` en otro orden cambia el último decimal.
El 31-dic el CI salió en verde; no se midió si el día 1 lo hace más probable.

**Propuesta.** Que la prueba compare los importes con una tolerancia (0,005) y lo demás con igualdad. No hace falta tocar la app.

**Cómo se sabe que está bien.** La suite pasa 10 veces seguidas.

**Dueño y fecha:** Frank, 2027-01-03.

## Cierre (2027-01-01)

La prueba compara los importes con una tolerancia de 0,005 y todo lo demás (meses, certeza, días, aislados) con igualdad. La app no cambia.
Pasa 10 de 10 corridas en la Mini. Lo lleva el PR del destrabe diario: `tickets/done/2027-01-01-destrabe-diario.md`.
