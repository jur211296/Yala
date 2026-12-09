---
id: 2026-12-04-bandeja-dos-cobros-misma-tanda-clave-propia
status: done
priority: medium
area: bandeja
created: 2026-12-04
updated: 2026-12-05
source: card tablero-bandeja-dos-cobros-de-la-misma-tanda-com-01jm; lote nocturno A de 2.3.1
---

# Bandeja: dos cobros de la misma tanda compartían la respuesta de «No es ese pago» y «Son distintos»

## Qué veía quien usa Yala

Dos cobros de Apple Pay que llegan en la misma tanda pueden nacer en el mismo milisegundo. «No es ese pago» y «Son
distintos» guardaban la respuesta con el origen y el instante de llegada, así que contestar «No» al primero también
lo contestaba para el segundo, y la Bandeja dejaba de preguntar por él.

## Qué se hizo

- Las dos respuestas usan ahora la clave completa de cada pendiente: origen, instante de llegada, fecha del cobro e
  importe. Es la misma que ya usaban las parejas de la IA (`BandejaIAParejas`), y el formato no cambia.
- **Lo ya contestado no se pierde**: se sigue leyendo con la clave de llegada de antes, sin migrar nada. Lo nuevo se
  escribe solo con la clave completa.
- Coste aceptado (decidido sin consultar): si alguien edita el importe o la fecha de un pendiente, la Bandeja vuelve a
  preguntar lo que ya contestó para él.

## Pruebas

`YalaTests/LoteNocturnoA/BandejaGemelosClaveTests` (5 casos): claves distintas con la misma llegada; un «No» al primer
gemelo no alcanza al segundo; la respuesta vieja se sigue leyendo; «Son distintos» vale solo para esa pareja; el
cableado de `InboxViewModel`.
