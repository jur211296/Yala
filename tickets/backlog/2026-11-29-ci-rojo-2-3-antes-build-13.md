---
id: 2026-11-29-ci-rojo-2-3-antes-build-13
status: backlog
priority: high
area: ci
created: 2026-11-29
updated: 2026-11-30
---
# Pruebas en rojo de 2.3 antes de la build 13

Segunda de tres sesiones antes de la build 13 (barrido → arreglo del CI → subida a TestFlight).

## Fuentes revisadas

- Corridas de `2.3` por push (29-nov, 23:55 Lima): las 15 últimas, en verde.
- Suite completa despachada por el barrido sobre la punta de `2.3`
  (https://github.com/jur211296/Yala/actions/runs/46347355757): **verde entera**, 3 tandas unitarias y 14 de interfaz
  (terminó el 30-nov a las 07:28 Lima; su tanda unitaria 1 corrió antes de la medianoche del 29).
- PR abiertos contra `2.3`: cuatro. A las 23:55 del 29 ninguno tenía un check en rojo; desde las 00:00 del 30 (Lima)
  los cuatro caen en la tanda unitaria 1 por el rojo de abajo.
- Lista de rojos del vigía: todas las altas de 2.3 resueltas.

## Lista de rojos

### 1. Flujo de caja el último día del mes (4 pruebas, todo PR de 2.3)

- `CashFlowProjectionCalculatorTests`: `incomeLine_appearsInIncomeResults`, `netFlow_incomeMinusExpense`,
  `totalProjected_sumsAllMonths`.
- `CashFlowScheduledCurrencyTests`: `monthTotal_sumsTheConvertedAmount`.

**Causa (medida):** las cuatro calculan la proyección con el reloj real. El último día del mes el calculador, por diseño,
ya no proyecta el mes en curso (no quedan días: `quedanDiasEnElMes`), y un pago vencido sin registrar se proyecta
mañana, que ya es el mes siguiente («una vencida el último día del mes cae en el siguiente»,
`FlujoMotorMesEntrada.swift`). Medido con fechas fijas: el 15, el 29 y el 1 dan lo esperado; el 30 de noviembre, el mes
en curso da 0 y el siguiente suma dos pagos (750 en vez de 375). La app hace lo decidido; las pruebas rompían la regla
`ahora-fijo-en-pruebas`.

**Arreglo:** las cuatro pruebas fijan su «ahora» en el día 15 del mes en curso (`midMonth`). Suite nueva
`YalaTests/CIRojo23Build13/FlujoUltimoDiaDelMesTests` con fechas fijas: un día cualquiera, el último día (el mes en
curso no proyecta y el vencido pasa al siguiente) y el día 1. Verificado el propio 30-nov, el día que fallaban: 46 de
46 en verde.

**Estado:** los dos ficheros de prueba existentes están fuera del `toca:` del encargo y la sesión era nocturna (sin
permiso posible). El arreglo queda en un PR en borrador con una card «Espera decisión» para Jürgen.

Si no entra, el rojo se va solo el 1-dic a las 00:00 de Lima y vuelve el 31-dic (y cada último día de mes).

### 2. Fallo de infraestructura de la corrida completa anterior (no es prueba)

La corrida completa del 29-nov cayó en la tanda 2 de interfaz porque GitHub no respondió al bajar un artefacto
(`ListArtifacts` agotó 5 intentos). No se tocó el workflow.

## Encontrado

- El PR de «≈ en el Resumen y Planificación» tiene además un rojo propio en el CI: la prueba de memoria del Panel
  (`MemoriaPorCicloTests`, «Recargas completas del Panel»), la del ticket
  `2026-11-29-memoria-por-ciclo-ruidosa-en-la-suite-entera`, que ya no es solo local.
- El ticket `ci-ui-nocturna-sin-runtime-en-la-imagen-20261112` no se reproduce hoy: las 14 tandas de interfaz
  arrancaron su simulador y ejecutaron pruebas.
