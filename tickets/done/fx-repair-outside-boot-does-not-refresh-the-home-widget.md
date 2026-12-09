---
id: fx-repair-outside-boot-does-not-refresh-the-home-widget
status: done
priority: low
area: currency
created: 2026-12-08
updated: 2026-12-08
source: resto del AC2 de `estadisticas-y-widget-no-se-enteran-de-tasas-nuevas` (lote L18, card zrtr), fuera de su toca
card: tablero-reparar-importes-provisionales-fuera-del-jz0c
---

# Reparar importes provisionales fuera del arranque no refresca el widget de inicio

## Qué le pasa al usuario

Cuando Yala repara importes que se guardaron con una tasa provisional fuera del arranque (tras «Empezar de cero» o
al importar registros), el Panel y Estadísticas se corrigen, pero el widget de la pantalla de inicio sigue con las
cifras de antes hasta el siguiente movimiento guardado o la siguiente tarea de segundo plano.

## Lo que ya está hecho (lote L18)

Las tasas nuevas sí refrescan ya el widget: todo escritor de tasas avisa por `announceRatesPersisted`, que postea
`.yalaExchangeRatesUpdated` y llama a `WidgetDataCache.updateCache`. Estadísticas recalcula con ese aviso. Lo que
queda es la reparación de importes, que vive en `TransactionUpdateService` y no estaba en el toca del lote.

## Propuesta

Tras una reparación que guardó algo, `WidgetDataCache.updateCache(context:)` (el mismo hook que el servicio de
tasas). Medir antes el coste: recalcula la foto entera. `ImportIntroSheet` ya actualiza el widget, pero ANTES de
reparar: el orden también hay que corregirlo.

## Criterio de hecho (AC)

- [x] Una reparación que guardó importes fuera del arranque refresca el widget.
- [x] Prueba con mutante (sin la llamada, el refresco no ocurre).

## Hecho (lote restos de tasas 2.4, 2026-12-08)

`TransactionUpdateService.updateProvisionalTransactions` pide la foto del widget con `ExchangeRateService.widgetRefresh`
(el mismo hook de `announceRatesPersisted`) dentro de `if savedCleanly`, junto a `incrementDataVersion()`: solo cuando
guardó algún cambio. Va en el escritor, así que cubre también el arranque (`updateCache` funde las peticiones de una
ventana). El orden de `ImportIntroSheet`, que refresca antes de reparar, queda cubierto sin tocar esa vista: la reparación
pide su foto después. No se midió el coste de la foto: es la misma petición fundida que ya hace cada guardado.

Pruebas: `YalaTests/LoteRestosTasas/ReparacionRefrescaElWidgetTests` (comportamiento + cableado). El mutante «pedirla
siempre tras recorrer la cola» solo lo caza el caso de cableado: sin red no se alcanza «cola con filas y nada cambió».
