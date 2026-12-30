---
id: 2026-12-30-prueba-mi-mes-falla-un-dia-30
status: backlog
priority: low
area: "tests, periodos"
created: 2026-12-30
updated: 2026-12-30
source: "Encontrado al correr la interfaz de YAL-858 el 30 de diciembre"
toca:
  - YalaUITests/CicloDeCobro/CicloDeCobroRestoUITests.swift
---
# La prueba de «Mi mes» en avisos e informes falla un día 30

**Qué le pasa a quien usa Yala.** Nada: la app está bien. Falla la prueba, y la nocturna de un día 30 saldría en rojo.

## Por qué

`test_statisticsNotice_andReport_useTheSameCycle` elige como día de cobro el de mañana y espera que las fechas empiecen por ese número
(líneas 104 y 109). El 30 de diciembre elige el 31; noviembre no tiene 31, así que el ciclo empieza el 30 y Presupuestos dice
«30 nov – 30 dic». Ocurre los días 30 si el mes anterior no llega a 31. Con la hora del simulador en Samoa (aún día 29), la prueba pasa.

## Arreglo posible

Esperar el día real de inicio, `min(mañana, último día del mes anterior)`, o fijar el reloj de la prueba.
