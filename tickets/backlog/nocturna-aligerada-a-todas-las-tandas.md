---
id: nocturna-aligerada-a-todas-las-tandas
status: backlog
priority: low
area: "ci, qa, pruebas de interfaz"
created: 2026-12-25
updated: 2026-12-25
card: YAL-777
source: YAL-769
---

# Decidir si todas las tandas de la nocturna de interfaz van con el simulador aligerado

Desde YAL-769 solo la tanda 15 arranca sin los servicios de iOS que Yala no usa. El 25-dic no rompió nada y las pruebas
tardaron lo mismo; ahorró calentamiento, pero con una sola pareja de corridas. Cifras: `lote-chico-pruebas-unit-y-nocturna`.

## Qué hay que hacer

1. Con cinco noches, comparar los pasos «Calentar el simulador» y «Calentar el runner de XCUITest» y los rojos de la tanda
   15 con los de las otras 21.
2. Si calienta al menos 2 min más rápido que la mediana y no tiene rojos propios: quitar el `if:` de «Aligerar el simulador»
   en `qa.yml` y la variable `UI_TANDA_ALIGERADA`. Si no, quitar el paso.

## Hecho cuando

Hay cifras de cinco noches y la decisión tomada.
