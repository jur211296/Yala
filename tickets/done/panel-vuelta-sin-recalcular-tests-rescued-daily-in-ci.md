---
id: panel-vuelta-sin-recalcular-tests-rescued-daily-in-ci
status: done
priority: high
area: "pruebas, CI, Panel"
created: 2026-12-03
updated: 2026-12-18
source: "lote L06 de 2.3.1 (cuarentena de pruebas inestables), encargo 2026-12-03-ci-cuarentena-y-medicion-8-dic"
---

# `PanelVueltaSinRecalcularTests` falla en el CI y pasa al repetirla, todos los días

**Dueño:** Frank. **Por qué importa:** la cuarentena pasa a «bloquear» el 8-dic. Esta suite está en la lista desde el
2026-12-03 (`qa/cuarentena.json`), así que mientras tanto su rescate no pone a nadie en rojo. **Vence el
2026-12-17**: para entonces, arreglada (y fuera de la lista) o borrada con su porqué.

**Lo medido** (anotaciones «Rescate fuera de cuarentena» de los jobs de unit, 261 corridas de `qa.yml`
del 27-nov al 3-dic): 24 rescates, todos los días con CI, en 5 de sus 6 casos.

| Caso | Rescates |
|---|---|
| `dataVersionQueSubioFuera_recalcula()` | 9 |
| `unRecalculoDescartadoConLaAppFuera_seRehaceAlVolver()` | 6 |
| `unGuardadoMientrasEstabaFuera_recalcula()` | 4 |
| `unRecalculoEnVueloCortadoAlIrse_seRehaceAlVolver()` | 4 |
| `volverSinQueNadaCambie_noRecalcula()` | 1 |

Ninguno quedó rojo tras repetirlo. Nació con el arreglo «volver a Yala no recalcula lo que no cambió»
(26-nov).

**Inferido, sin medir:** la suite espera con relojes fijos (`settle` duerme 250 ms tras `isReady`;
`goAwayAndComeBack` duerme 400 ms y cuenta `debugCalculationRuns`). En un runner cargado, el recálculo
puede no haber terminado —o el de la carga inicial puede caer dentro de la ventana— y la cuenta sale
corrida. El arreglo probable es esperar a una condición (el recálculo terminado) con tope, no a un reloj.

**Hecha cuando:** la suite espera condiciones y no tiempos, una semana de CI sin rescatarla, y sale de
`qa/cuarentena.json` en el mismo PR del arreglo (o en uno propio a la rama de integración).

## Arreglado en PR #1365 (2026-12-07)

Se confirma lo inferido: la suite esperaba 250 ms y 400 ms de reloj. Ahora espera condiciones con tope de 30 s, leídas
de los contadores de depuración del Panel:

- **Carga inicial asentada:** `isReady`, tantos cálculos hechos como esperas abiertas, y ninguna carga en curso.
- **La vuelta:** cuenta las esperas que se abren **al volver**, no desde la ida. Si abrió alguna, espera a que se hagan
  sus cálculos y no quede carga en curso. Si no abrió ninguna, no hay nada que esperar y el caso «no recalcula» afirma
  cero esperas y cero cálculos.

**Cifras en la Mini** (`Yala Dev`, iPhone 17 Pro con iOS 27.2, 10 iteraciones seguidas por caso, `yes` en todos los núcleos):
antes del arreglo, 10/10 con carga ~21 y 10/10 con carga ~44; después, 10/10 con carga ~71. **La Mini no reproduce el
rojo del CI**, así que la prueba que discrimina es el mutante, no la cuenta.

**Mutantes** (2 de 2 veces cada uno): con «volver al Panel» recargando siempre cae `volverSinQueNadaCambie_noRecalcula`;
con «volver» sin recargar nunca caen los cuatro casos que exigen recálculo. `elFrenoApuntaLoQueDescarta` no depende de
esa decisión y sigue verde en los dos.

**Sigue en `qa/cuarentena.json`**: sale tras una semana de CI sin rescate, en un PR propio.

## Medición del 8-dic

Del 3-dic (entrada en la lista) al 8-dic 00:00 Lima: rescatada dentro de la lista 4 casos el 3-dic (push a `2.3.1`),
antes del arreglo; ninguno después. El arreglo mergeó el 7-dic a las 12:40, con menos de un día de CI detrás:
**sigue en la lista** hasta una semana sin rescate o hasta el 17-dic. Cifras: `docs/verificacion/medicion-2026-12-01/README.md`, §4.

## Cerrado el 2026-12-18: sale de la cuarentena

**Lo medido:** del 8 al 19-dic, 521 corridas de `qa.yml` y 289 con pruebas unitarias, desde el día siguiente al arreglo:
**cero rescates y cero rojos** de la suite (anotaciones «Rescatado al repetirlo», «Rescatado en cuarentena», «Rescate
fuera de cuarentena» y «Test en rojo» de cada job). Antes del arreglo eran 24 en una semana. En la Max, sus 6 casos ×3
repeticiones en verde. Sale de `qa/cuarentena.json` sin tocar la prueba (card YAL-341; lote
`tickets/done/2026-12-18-lote-cuarentena-pruebas-rapidas-saldo-inicial.md`).
