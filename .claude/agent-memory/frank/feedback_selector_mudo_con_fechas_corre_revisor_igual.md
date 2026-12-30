---
name: feedback-selector-mudo-con-fechas-corre-revisor-igual
description: checklist-elegir sale con exit 3 en lógica de ocurrencias de pagos planificados; el encargo pedía revisor por «fechas» y el revisor a mano cazó 3 bordes reales en 2 rondas
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Selector mudo con fechas: revisor igual"
---

Si el encargo pide revisor con checklist para «dinero, nube, migraciones, fechas o formularios» y `checklist-elegir.py`
sale con exit 3, se lanza igual UN `revisor-checklist` con un ítem ad hoc del área y los ítems de `pruebas` que apliquen.

**Why:** 2026-12-03, lote E de hallazgos 2.3.1. El selector solo casa patrones de períodos (`DateInterval`, `-1 s`) y no
vio la lógica de ocurrencias (`ScheduledDraftOccurrenceLogic`). El revisor a mano encontró: un pendiente con la fecha
editada a después de la próxima no se retiraba, un adelanto en un día ya pagado tampoco, y —en la ronda 2— que mi arreglo
del primero rompía los pagos de lunes y jueves (`heldOccurrence` no conoce `selectedWeekdays`). Los tres con escenario.

Confirmado el 2026-12-30 (YAL-858, «Mi mes» en la web): selector mudo otra vez, y el revisor con seis ítems propios encontró en una
ronda cuatro casos reales que 65 pruebas en verde no veían. Lanzarlo **antes** de la suite unitaria ahorra repetirla.

**How to apply:** el ítem ad hoc nombra la función, los dos caminos que la llaman (incluido un PR abierto que la usará)
y los bordes del calendario: semanal de varios días, adelanto fechado hoy, fecha editada, futura, atrasada. Y antes de
«reinterpretar» una fecha que llega, prueba un pago de varios días por semana. Relacionado:
[[reference-selectores-del-gate-comparan-contra-2-3]], [[feedback-revision-independiente-antes-del-gate]].
