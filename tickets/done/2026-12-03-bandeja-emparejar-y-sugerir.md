---
id: 2026-12-03-bandeja-emparejar-y-sugerir
title: "Lote L09 · Bandeja: emparejar y sugerir"
status: done
priority: high
area: Bandeja
version: 2.3.1
created: 2026-12-03
cards:
  - tablero-lote-l09-bandeja-emparejar-y-sugerir-2j1k
  - tablero-bandeja-emparejar-mejor-dos-pagos-planif-hlb7
  - tablero-bandeja-enlace-asociar-un-pago-ya-hecho-5v6y
  - tablero-bandeja-sugerir-subcategoria-y-cuenta-mi-rnm0
  - tablero-gasto-compartido-con-categoria-asignada-2vdt
---

# Lote L09 · Bandeja: emparejar y sugerir

Pedidos de Jürgen del 1 y 2-dic sobre la Bandeja, puesto 5 de 2.3.1.

## Qué cambia para quien usa la app

1. **Dos pagos planificados parecidos se emparejan por importe.** Con Apple One (-14,58) e iCloud+ (-12,76) y dos
   cobros «APPLE.COM/BILL» seguidos, la Bandeja pregunta «¿Es tu pago Apple One?» por el de -14,80 y «¿Es tu pago
   iCloud+?» por el de -12,72. Antes iCloud+ no casaba con nada y Apple One se preguntaba por el cobro más cercano en
   días.
2. **«Ya lo apunté: elegir el registro»** en la hoja de un pendiente de pago planificado: se elige el registro ya
   guardado, el pago queda cumplido y el pendiente sale de la Bandeja, sin ir a Planificación.
3. **Sugerencia en vivo** al escribir la descripción de un pendiente: subcategoría de la memoria de comercios (sin pisar
   la elegida a mano) y cuenta de tus registros con esa descripción cuando el pendiente no trae cuenta.
4. **«Editar» de un gasto compartido** enseña la categoría que le pusiste en la Bandeja, la misma que el detalle.

## Decisiones

Las del Paso 0 del encargo, copiadas al PR.

## Pruebas

- `YalaTests/BandejaEmparejarYSugerir/` (emparejar por importe, sugerencia en vivo con su medición, editar compartido).
- `YalaUITests/BandejaEmparejarYSugerir/BandejaAsociarPagoHechoUITests`.
