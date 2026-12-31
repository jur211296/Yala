---
id: 2026-12-30-uitest-comparativa-rojo-el-30-de-diciembre
status: backlog
priority: low
area: "tests, reports"
created: 2026-12-30
updated: 2026-12-30
source: "Encontrado al correr la interfaz de YAL-876, el 30-dic-2026"
toca:
  - YalaUITests/Flows/Revision23FlujoComparativaUITests.swift
---
# La prueba de la Comparativa falla los días 28 a 30 de algunos meses

**Qué le pasa a quien usa Yala.** Nada: la frase de la pantalla es correcta. Falla la prueba, y puede poner en rojo la nocturna.

## Por qué

`test_comparative_opensByCategory_saysTheExactRange_andNoNA` espera un tramo de días a cada lado («1–11 de noviembre comparado con el 1–11
de octubre») salvo el día 1 y el último del mes. El 30 de diciembre el tramo de noviembre es el mes entero, así que la app dice «1 – 30 de
diciembre comparado con noviembre», con un solo guion. Medido el 30-dic-2026 en el simulador. Por la misma cuenta debería fallar el día 30 de
los meses que siguen a uno de 30 días y tienen 31 (mayo, julio, octubre y diciembre), y del 28 al 30 de marzo.

## Arreglo

Pedir los dos tramos solo si el día es menor que los días del mes **y** que los del mes anterior.

## Cómo se sabe que está listo

La prueba pasa con la fecha en un 30 de diciembre y en un día 15.
