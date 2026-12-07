---
id: 2026-12-07-uitest-guia-viven-en-mas-no-encoge-la-barra
status: backlog
priority: low
area: "tests, primeros-pasos, guias"
created: 2026-12-07
updated: 2026-12-07
owner: frank
card: tablero-la-prueba-de-la-guia-tus-presupuestos-vi-ejhh
source: "lote «Pruebas de interfaz en rojo en 2.3.1» (7-dic-2026)"
---

# `GuiasSenalanBienUITests.test_avisoVivenEnMas_despliegaLaBarra_yTocarMasSigue` no consigue su escenario

## Qué se midió

- CI del 5-dic (run 47475783671, tanda 9): rojo 3 de 3 en `GuiasSenalanBienUITests.swift:107`, «El escenario necesita
  la barra encogida, sin «Más» a la vista».
- En la Max el 7-dic (iPhone 17 Pro, iOS 27.2, base `2f962ff51`): el mismo rojo a la primera, en 15 s.
- El último fotograma del vídeo: el Panel del paso 3 (saldo, mazo de Primeros pasos, «Tus finanzas» y tres «Últimos
  registros») casi cabe en la pantalla. Los tres arrastres cortos (del 70 % al 55 % del alto) apenas lo mueven y la
  barra de pestañas no se encoge: «Más» sigue a la vista.

## Causa (inferida del vídeo)

Es la prueba. El Panel progresivo (nada de Planificación ni filtros hasta los pasos 3-4) dejó el contenido demasiado
corto para que tres arrastres cortos encojan la barra. El producto no está en juego: la guía se prueba después, con la
barra encogida.

## Qué se hizo en el lote

`YalaUITests/GuiasSenalanBien/` queda fuera del alcance del lote: el caso va a `qa/cuarentena.json` con este ticket.

## Hecho cuando

La prueba encoge la barra de forma fiable (arrastrar hasta que «Más» desaparezca, con techo de intentos, sin perder el
mazo de vista; o una semilla con más contenido) y pasa en el CI.
