---
id: 2026-12-30-prueba-de-la-persona-ana-necesita-bajar-la-pantalla
status: backlog
priority: medium
area: "tests, compartido"
created: 2026-12-30
updated: 2026-12-30
source: "Gate de YAL-879; dueño Frank, para el 2027-01-06"
toca:
  - YalaUITests/CompartidoDetallePersona/CompartidoDetallePersonaUITests.swift
---
# Dos pruebas de Compartido › Personas no encuentran a Ana porque quedó más abajo

**Qué le pasa a quien usa Yala.** Nada: la tarjeta de Ana está, hay que bajar la pantalla para verla.

## Qué pasa

`CompartidoDetallePersonaUITests` falla en `test_person_opensWithTheThreeChipsAndTheGroupFilter` y en
`test_filter_oneGroup_settlesOnlyThatGroupWithTheUsualButton` con «No sale la tarjeta de Ana» (iPhone 17 Pro, iOS 27.2, 30-dic).
En la grabación, la frase de la Gota y «Dividir una boleta» ocupan media pantalla y solo caben Beto y Caro. La lista es perezosa, así
que la tarjeta de Ana no existe hasta bajar.

No lo causa YAL-879: su cambio en la app da el mismo orden de grupos que antes (los dos `SortDescriptor` son iguales, medido), y las
personas van por importe. No se corrió la base sin ese cambio.

## Arreglo

En `openAna`, bajar la pantalla hasta que aparezca la tarjeta. Mirar también `CompartidoSeccionPersonasUITests`, que busca a Ana y a
Caro igual.

## Listo cuando

Las tres pruebas de la clase pasan en el iPhone 17 Pro.
