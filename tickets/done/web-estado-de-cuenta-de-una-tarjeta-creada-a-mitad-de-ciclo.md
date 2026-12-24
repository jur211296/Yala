---
id: web-estado-de-cuenta-de-una-tarjeta-creada-a-mitad-de-ciclo
status: done
priority: medium
area: "web, credit-cards"
created: 2026-12-23
updated: 2026-12-23
source: "encargo 2026-12-23-dinero-2-grupos-ventas-tarjetas-panel (YAL-730)"
---

# En la web, el saldo inicial de una tarjeta creada a mitad de ciclo sale como gastado desde el corte

La app lo cuenta como facturado si el pago de ese corte seguía abierto al crear la tarjeta (YAL-730). La web calcula lo mismo
en `estadoDeCuenta` (`webapp/src/worker/lecturas/tarjeta.ts`) con la regla anterior, así que las dos no coinciden.

## Qué hacer

Portar `CreditCardStatementLogic.Entry.isInStatement`. Comprobar antes que el día de alta del saldo (`createdAt`) llega a la web.

## Resuelto

Lo hizo el lote de dinero 3 (https://github.com/jur211296/Yala/pull/1693, YAL-740), que entró en 2.4 junto con #1685.
