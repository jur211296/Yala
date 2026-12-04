---
id: 2026-11-29-memoria-por-ciclo-ruidosa-en-la-suite-entera
status: backlog
priority: low
area: "pruebas, rendimiento"
created: 2026-11-29
updated: 2026-11-29
---
# La prueba de memoria por ciclo sale roja en la suite unitaria entera, en local

Visto en el gate del arreglo del conflicto del PR de notificaciones 2.3 (29-nov-2026, Mini, simulador iPhone 17 Pro).
Al correr `YalaTests` entero en local, la suite «Lote 6 · la memoria no sube por cada recarga completa»
(`MemoriaPorCicloTests`) dio 3 rojos de 3:

- «Recargas completas del Panel: la huella no crece del ciclo 2 al último» (línea 159): creció más de 4 MiB.
- «Lecturas completas de Spotlight: la huella no crece del ciclo 2 al último» (línea 180): creció más de 4 MiB.
- «Control: un contexto por ciclo que no se suelta … sí hace crecer la huella» (línea 206): **no** creció.

Que el control falle al revés que los otros dos indica que la medición está contaminada, no que haya fuga: la huella
del proceso la mueven las otras suites que Swift Testing corre en paralelo (`.serialized` solo ordena dentro de la
suite). Lo medido:

- La misma suite, aislada (con las 7 suites del PR), pasa: 51 tests en 8 suites, verde.
- El CI de `2.3` corre `YalaTests` entero y la pasa (corridas del 29-nov, todas verdes).
- La suite entera local tardó 652 s y dio 17 022 tests en 2 096 suites con solo estos 3 rojos.

Qué hacer: que la suite mida sin vecinos. Opciones, por orden de coste: marcarla para correr sola
(un trait que la saque de la paralelización global, o moverla a un plan aparte), o medir la huella con un
proceso propio. Mientras tanto, un rojo de esta suite en una corrida local entera no es una regresión: se repite aislada.
