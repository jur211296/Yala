---
id: nocturna-interfaz-con-simulador-aligerado
status: done
priority: low
area: "ci, qa, pruebas de interfaz"
created: 2026-12-24
updated: 2026-12-25
card: YAL-769
source: YAL-744
---

# Probar la nocturna de interfaz con el simulador aligerado

Los unit apagan 136 servicios de iOS que Yala no usa antes de arrancar (`qa/scripts/ci-simulador-aligerar.sh`). La interfaz corre con el
iOS entero. Cada tanda gasta 8-16 min en calentar el simulador y el runner, así que ahí puede haber ahorro, pero no está medido.

El riesgo es que alguna prueba necesite un servicio apagado: la lista incluye `chronod` (widgets), `assistantd` (Siri) y `healthd` (Salud).

## Qué hay que hacer

1. Aligerar una sola tanda, con el script antes de «Calentar el simulador», y comparar sus tiempos y rojos con los de la noche anterior.
2. Si gana y no rompe nada, pasar a todas. Si rompe una suite, quitar su servicio de la lista.

## Hecho cuando

Hay cifras de una noche y la decisión tomada.

## Resultado (2026-12-25)

No rompe nada y ahorra poco (calentamiento, no pruebas): se queda en una sola tanda, la 15, y no se pasa a todas todavía.
Las cifras, en `lote-chico-pruebas-unit-y-nocturna`; lo que falta, en `nocturna-aligerada-a-todas-las-tandas` (YAL-777).
