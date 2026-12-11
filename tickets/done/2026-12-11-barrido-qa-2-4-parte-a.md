---
id: 2026-12-11-barrido-qa-2-4-parte-a
status: done
priority: medium
area: qa
created: 2026-12-11
updated: 2026-12-11
source: barrido QA de 2.4, parte A, antes de la build 1 (docs/qa/barrido-2-4-build-1/parte-a/informe.md)
---
# Hallazgos del barrido QA de 2.4, parte A

El barrido del 11-dic-2026 recorrió la app entera sobre `origin/2.4` (merge de la vista Más), menos ventas en cuotas.
Encontró un hallazgo nuevo, de gravedad baja, que no frena la subida. **La subida puede seguir (parte A): sí.** El
informe entero está en `docs/qa/barrido-2-4-build-1/parte-a/informe.md` y la tanda en `tanda.md`, en la misma carpeta.

## H1 · Planificación: con cuatro chips, el chip elegido queda fuera de pantalla

- **Card:** `tablero-planificacion-con-cuatro-chips-el-chip-e-0n6t` (backlog de 2.4, cierre autónomo).
- **Gravedad:** baja. **Frena la subida: no.** Se llega igual deslizando la barra de chips.
- **Qué pasa:** Planificación tiene desde 2.4 cuatro chips: Presupuestos, Planificados, Cuotas y Metas. En el iPhone
  17 Pro, al tocar «Metas», la barra vuelve al principio y el chip elegido queda fuera de la pantalla, así que no se ve
  cuál está marcado. En el iPhone SE con texto XXL solo caben «Presupuestos» y «Planificados», sin ningún trozo del
  tercero que invite a deslizar.
- **Desde:** 2.4. El tercer y el cuarto chip llegaron con Cuotas
  ([#1431](https://github.com/jur211296/Yala/pull/1431)) y Metas ([#1434](https://github.com/jur211296/Yala/pull/1434)).
  En 2.3.1 había dos chips y cabían.
- **Capturas:** `docs/qa/barrido-2-4-build-1/parte-a/capturas/h1-metas-17pro.jpg` y `h1-metas-se-xxl.jpg`.
- **Hecho cuando:** al elegir cualquier chip, ese chip queda a la vista, y en el SE con texto XXL se nota que hay más.
  Con prueba de interfaz.

## Descartado en la misma sesión

La frase de predicción del presupuesto no se corta con texto XXL en el SE: salta a una segunda línea que en la captura
quedaba bajo la barra de pestañas. La card se creó por error y se cerró con esa nota
(`tablero-presupuestos-con-texto-xxl-en-el-iphone-sv7l`).
