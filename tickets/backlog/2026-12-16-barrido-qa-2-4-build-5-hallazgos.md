---
id: 2026-12-16-barrido-qa-2-4-build-5-hallazgos
status: backlog
priority: low
area: qa
created: 2026-12-17
updated: 2026-12-17
card: YAL-524
source: Barrido QA de 2.4 antes de la build 5 (card YAL-524, https://linear.app/yala-pe/issue/YAL-524). Informe en docs/qa/barrido-2-4-build-5/informe.md
---

# Hallazgos del barrido de 2.4 antes de la build 5

Siete hallazgos. El único grave va arreglado. Quedan abiertos H5, H6 y H7, y ninguno frena la subida.

## H1 · Una pregunta vieja podía borrar de iCloud los registros de otro dispositivo — grave, arreglado

- Qué pasaba: la vuelta a iCloud de una cuenta migrada, retomada días después, pregunta «¿Seguir volviendo?» si otro
  dispositivo escribió en ese iCloud. Si la persona tocaba «Ahora no» y cancelaba la vuelta, la pregunta seguía en
  memoria hasta cerrar la app. Al volver a Almacenamiento salía otra vez, y «Empezar sin ellos» borraba de iCloud esos
  registros sin ninguna vuelta en curso. Lo borrado no se recupera.
- Desde: nuevo (#1513), nunca publicado. Lo encontró el revisor con checklist sobre los 15 PR juntos.
- Arreglo: la pregunta depende de la fase de la vuelta, la hoja se cierra sola si la vuelta sale, y antes de borrar se
  relee el journal. Pruebas: `VueltaCuentaMigradaTests.rePregunta_soloConLaVueltaParadaAhi` y `cableado_noBorraSinVuelta`.
- Lo que el simulador no monta: la vuelta real con CloudKit y dos dispositivos. Guion en `tanda.md`.

## H2 · Una transferencia de la Bandeja podía quedar con la misma cuenta a los dos lados — media, arreglado

- Qué pasaba: elegir la moneda de la otra cuenta en la cápsula del monto, o escribir una descripción que recordaba esa
  cuenta, la ponía también como propia. «Guardar» se apagaba sin decir por qué.
- Desde: nuevo (#1486).
- Resto conocido, raro: volver a «Gasto», poner esa cuenta y volver a «Transferencia». Anotado en YAL-552.

## H3 · Cortes y tapados en el iPhone SE — baja, arreglado

- La frase del hito de 50 registros salía «Con el resumen con IA descubres patrone…», y «Ahora no» quedaba al borde.
- La Bandeja vacía decía «Aquí llega lo que Yala apunte por ti: voz, fot…».
- La barra de pestañas tapaba a Yala IA y su frase en la carga lenta del Panel.
- El título «Bandeja de Entrada» unas veces iba en una línea y otras en dos.
- Desde: nuevo (#1493, #1494) y build 4 (#1501, la Bandeja).

## H4 · Con texto XXL, el vacío de Saldo del Panel se cortaba — baja, arreglado

- «Here you'll see how your bala…» en inglés, también en el iPhone 17 Pro. Desde: nuevo (#1493).

## H5 · Una transferencia a otra moneda no dice cuánto llega a la otra cuenta — baja, abierto

- Card: [YAL-552](https://linear.app/yala-pe/issue/YAL-552). S/ 42.50 suman $ 11.61 en la otra cuenta y la app solo
  enseña S/ 42.50. Pide diseño.

## H6 · En el iPhone SE sin cuentas, «Crea tu primera cuenta» tapa la frase del vacío de Saldo — baja, abierto

- Se ve al desplazar. El botón flotante ya estaba; la frase larga es nueva (#1493). No se tocó: moverlo es diseño.

## H7 · Dos pruebas fallan según la máquina — de proceso, abierto

- Card: [YAL-553](https://linear.app/yala-pe/issue/YAL-553). No afectan a quien usa la app.
- `CursorDelMontoEnLosDemasCamposTests` llama a UIKit fuera del hilo principal desde #1519: falta `@MainActor`. En la app
  ese código corre siempre en el hilo principal.
- `VolverAProSandboxTests` (3 casos): cayeron en una corrida entera de dos; a solas pasan. `Product.products` vuelve
  vacío si otra suite habló antes con la tienda (inferido). El CI repite los rojos a solas, así que no frena un PR.
- Desde: nuevo (#1510 y #1519).
