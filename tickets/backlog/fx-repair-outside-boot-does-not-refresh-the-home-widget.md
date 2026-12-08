---
id: fx-repair-outside-boot-does-not-refresh-the-home-widget
status: backlog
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

- [ ] Una reparación que guardó importes fuera del arranque refresca el widget.
- [ ] Prueba con mutante (sin la llamada, el refresco no ocurre).
