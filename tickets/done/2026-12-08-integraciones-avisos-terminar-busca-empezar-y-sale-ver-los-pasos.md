---
id: 2026-12-08-integraciones-avisos-terminar-busca-empezar-y-sale-ver-los-pasos
status: done
priority: medium
area: integraciones
created: 2026-12-08
updated: 2026-12-28
source: Gate de «Tutoriales 2.4, parte 1» (8-dic) sobre origin/2.4 tras mergear Integraciones 2.4 parte 2
---
# La prueba de Avisos espera «Empezar» al terminar y el detalle enseña «Ver los pasos otra vez»

`YalaUITests/IntegracionesGuia24/IntegracionesGuia24UITests#test_avisos_hastaElPasoQueEscucha_conUnAvisoDeEjemplo`
cae en la línea 112 («Terminar» no volvió al detalle), 2 de 2 corridas en el iPhone 17 Pro (iOS 27.2), también aislada.

Medido en el vídeo del `.xcresult`: «Terminar» SÍ vuelve al detalle de Avisos de apps. Lo que cambia es el detalle: «Listo,
a probar» deja Yape configurado (`IntegracionGuiaView.alTerminarLosPasos` → «Esperando el primer aviso»), y con una app
configurada el detalle ya no pinta `integracion_start` sino `integracion_steps_again` («Ver los pasos otra vez»,
`IntegracionDetalleView.swift:425`). La prueba espera el botón de antes.

En el CI del PR de la parte 2 las pruebas de interfaz salieron SKIPPED, por eso entró en rojo. Captura:
`capturas/2026-12-08-tutoriales-2-4-parte-1/encontrado-integraciones-terminar-vuelve-a-ver-los-pasos.png`.

Arreglo propuesto (solo la prueba): esperar `integracion_start` o `integracion_steps_again`, o mejor la cabecera del
detalle, que existe en los dos estados.

## Resuelto (2026-12-28, lote YAL-789)

Es el mismo fallo que `2026-12-15-prueba-guia-avisos-apps-espera-detalle-sin-conectar` (YAL-462), arreglado con él.
