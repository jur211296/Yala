---
id: 2026-12-15-prueba-guia-avisos-apps-espera-detalle-sin-conectar
status: done
priority: low
area: integraciones-guias-2-4
created: 2026-12-15
updated: 2026-12-28
source: Gate de la pieza 4 de la mascota (YAL-450). Card YAL-462.
---
# La prueba de la guía de avisos de apps espera el detalle «sin conectar» tras un aviso que conecta Yape

Card: [YAL-462](https://linear.app/yala-pe/issue/YAL-462).

## Qué pasa

`IntegracionesGuia24UITests.test_avisos_hastaElPasoQueEscucha_conUnAvisoDeEjemplo` cae en la línea 112: «Terminar» no
volvió al detalle. En el vídeo del `.xcresult`, el detalle sí vuelve. Como el aviso de ejemplo (`-uitest-integracion-guia-llega`)
deja Yape conectada, enseña la vista de conectada («Esperando el primer aviso», «Ver los pasos otra vez») y no la de
«sin conectar», que es la que lleva `integracion_start`.

## Medido

- Roja 3 de 3 en el simulador iPhone 17 Pro, iOS 27.2: una vez en el gate y dos más sola, con el centinela limpio.
- También roja con `IntegracionGuiaView.swift` vuelto a `origin/2.4`, así que no la causa la cabecera de Yala IA. Es preexistente.

## Qué decidir

Si la prueba tiene que esperar `integracion_steps_again` (la vista de conectada) o si «Terminar» tenía que dejar la
integración sin conectar. Lo segundo sería un bug de producto.

## Resuelto (2026-12-28, lote YAL-789)

La app hacía lo correcto: «Listo, a probar» deja Yape configurada. La prueba espera ahora el detalle de Avisos con «Ver los
pasos otra vez» y sin «Empezar». Verde tres veces seguidas.
