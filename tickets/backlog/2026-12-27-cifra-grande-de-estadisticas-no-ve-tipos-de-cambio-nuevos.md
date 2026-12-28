---
id: 2026-12-27-cifra-grande-de-estadisticas-no-ve-tipos-de-cambio-nuevos
status: backlog
area: statistics
priority: medium
created: 2026-12-27
updated: 2026-12-27
source: "revisor con checklist del gate de YAL-24; leído en el código, sin reproducir"
---

# La cifra grande de Estadísticas no se entera de los tipos de cambio nuevos

## Qué pasa

Con Estadísticas a la vista y cuentas en otra moneda, si llegan tipos de cambio nuevos, el Panel actualiza «Tu saldo hoy»
y la cifra grande de Estadísticas se queda con la de antes, y con su «≈». Se corrige al recargar los datos o cambiar algo.
Es anterior a YAL-24, pero ahora se nota más: las dos pantallas prometen la misma cifra.

## Por qué (leído, falta reproducirlo)

`StatisticsExchangeRateObserver` (`DetailContainerView.swift`) recalcula sin recargar, así que `dataGeneration` no avanza.
`StatsHeroMoneyInputs` solo lleva esa generación: sus entradas quedan iguales y el hero no vuelve a pedir la cifra. La
memoria compartida (`StatsMoneyTodayMemory`) usa la misma firma y también devolvería la guardada.

## Cómo se arregla

Sumar a `StatsHeroMoneyInputs` un contador que avance con `yalaExchangeRatesUpdated`. Prueba: con la misma generación y
otra tasa, las entradas difieren.
