---
id: 2026-12-31-pruebas-de-cuotas-esperan-un-guardar-que-no-se-asienta
status: backlog
priority: low
area: "app, qa"
created: 2026-12-31
updated: 2026-12-31
source: Encontrado en YAL-890 al correr las pruebas de interfaz de Cuotas en la Mini.
toca:
  - YalaUITests/Cuotas24/Cuotas24UITests.swift
  - YalaUITests/Cuotas24/AdelantoParcial/AdelantoParcialUITests.swift
  - YalaUITests/Support/XCUIApplication+Yala.swift
---
# Dos pruebas de cuotas caen esperando a que «Guardar» se quede quieto

Para quien usa la app no cambia nada: el formulario guarda bien. Lo que falla es la prueba.

**Qué pasa.** `Cuotas24UITests#test_chipCuotas_registraUnaCompraEnCuotas` (línea 150) y `AdelantoParcialUITests#test_adelantarCuotas_laHojaSimulaYElCalendarioMarcaLasAdelantadas` (línea 56) caen con «"Guardar" no dejó de moverse», tras escribir el monto.

**Medido el 31-dic-2026** en la Mini (iPhone 17 Pro, iOS 27.2, Xcode 27.3): una corrida de cada una, las dos en rojo. La misma espera cayó en una prueba nueva con el código de la app sin tocar, así que no lo trajo YAL-890. Quitada la afirmación y dejada solo la espera, esa prueba nueva guarda y sigue en verde.

**Sospecha, sin medir.** `waitForSettledLayout` pide que el teclado acabe dentro de la ventana (`keyboard.frame.maxY <= windowMaxY + 0.5`). Si el teclado numérico mide más en iOS 27.2, la espera no se cumple nunca.

**Pista del mismo día.** En el PR #1830, `Metas24UITests` cayó dos veces porque este simulador compartido no pintaba el teclado, y pasó en uno recién creado. Puede ser la misma causa: lo primero es repetir estas dos en un simulador nuevo.

## Cómo se sabe que está listo

Las dos pruebas pasan tres veces seguidas en el simulador de la Mini y en el CI, y la espera sigue detectando un botón que se mueve.

## Plan

Dueño: Frank. Revisar antes del 14-ene-2027. Primero se mide el marco del teclado y el de «Guardar» en el momento del fallo; según salga, se corrige la espera compartida o el formulario.
