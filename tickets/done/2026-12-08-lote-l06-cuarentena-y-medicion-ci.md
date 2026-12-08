---
id: 2026-12-08-lote-l06-cuarentena-y-medicion-ci
status: done
priority: high
area: "CI, pruebas"
created: 2026-12-08
updated: 2026-12-08
source: "encargo 2026-12-08-l06-cuarentena-pruebas-inestables-y-medicion-ci-macos-8-dic-2-4 (card tablero-lote-l06-ci-cuarentena-y-medicion-del-8-v7ad)"
---

# Lote L06 · Medición del 8-dic: cuarentena y CI de macOS

Dos mediciones de la semana del 2 al 8-dic (00:00 Lima), hechas el 8-dic a la 01:30.

## 1. Cuarentena: no se promueve

Criterio (opción A de Jürgen, 1-dic): ningún PR cae por un rescate fuera de lista desde que la lista tuvo las tres
familias (3-dic, 09:16 Lima). **No se cumple:** el PR «Tirones 2.3.1 · 1» (5-dic) terminó con
`MemoriaPorCicloTests/recargasDelPanel_noHacenCrecerLaMemoria()` rescatada fuera de lista, y la nocturna de `2.3.1`
del 6-dic rescató `EmpujonFinDeArranqueTests/panelCargado_elEmpujonNoRecalcula()`. 1 de 71 PR con unit habría
quedado en rojo. `qa/cuarentena.json` y `CUARENTENA_ILEGIBLE` siguen en `observar`; la lista no se toca.

Las tres familias tienen dueño (Frank) y ticket vivo; su arreglo (7-dic) tiene menos de un día de CI, así que
siguen en la lista hasta el 17-dic. Opciones para Jürgen y cifras: `docs/verificacion/medicion-2026-12-01/README.md`, §4.

## 2. CI de macOS: las opciones 1 y 2 sirven; el PR no mejora

- Consumo: 4 250 → 3 727 min/día. El push gasta la mitad (1 091 → 532 min/día).
- Nocturna: termina antes de las 07:00 todas las noches (antes, 3 de 7 pasaban; una hasta las 09:24).
- PR que compila: p90 112 → **194 min** (p50 59 → 67). La cola de las tandas de unit sube (p90 36 → 78 min).
- p90 > ~60 min: **se propone a Jürgen la opción 6** (más plazas con GitHub Enterprise Cloud). No se aplica.

Tablas: `docs/ci-macos-propuesta/README.md`, «Medido el 8-dic»; cifras en `medicion/cifras-2026-12-02-al-07.json`.

## Encontrado

- `EmpujonFinDeArranqueTests/panelCargado_elEmpujonNoRecalcula()` vuelve a ser intermitente (su ticket de
  noviembre está cerrado): card nueva en el tablero.
- El workflow de `1.0` aún lee la cuarentena de `origin/2.3`, que ya no existe: corre sin lista. Se arregla al
  llegar `2.3.1` a `1.0`.
