---
id: cruce-correo-gasto-grupo-y-ciclo
status: done
priority: medium
area: "inbox, groups, conciliador"
created: 2026-12-22
updated: 2026-12-22
card: YAL-705
source: "Jürgen, 22-dic-2026"
---

# El correo del banco se cruza con los gastos de grupo planificados, y «Ciclo» se alinea en Conciliar

## Qué cambia

- Un correo o Apple Pay que cobra un gasto de grupo planificado ya no queda suelto en la Bandeja. Con el caso de Jürgen
  (Movistar S/ 89.90, «Internet» S/ 89.00 entre dos), la Bandeja pregunta «¿Es tu gasto de grupo «Internet»?» con el total
  real y la cuota nueva (S/ 44.95).
- Con «Sí», el borrador del grupo toma la cuota nueva y su formulario abre con S/ 89.90. «Separar» está en ese formulario.
- El mes siguiente, el mismo comercio por el mismo monto se une solo. Con otro monto, vuelve a preguntar.
- En reparto por montos exactos la cuota no cambia sola: el formulario avisa hasta que los montos sumen el total nuevo.
- En «Conciliar con tu banco», «Ciclo» va en una línea y alineada con «Cuenta».

## Cómo quedó

- Se compara contra el total del grupo (`GastoDeGrupoPlanificado`), no contra la cuota. El total real sale de
  `joinRecordRaw`; no hay campos nuevos en el modelo.
- Al aprobar un gasto de grupo que absorbió un cargo, su borrador se queda como marca aprobada fuera de Archivados: es lo
  que recuerda el comercio y el monto (`ScheduledPaymentDraftService.keepAsLearnedMark`). Antes se borraba siempre.
- Un cargo en otra moneda que se confirme se une, pero conserva el total y la cuota planificados.
