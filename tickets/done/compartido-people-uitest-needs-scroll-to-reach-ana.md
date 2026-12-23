---
id: compartido-people-uitest-needs-scroll-to-reach-ana
status: done
priority: low
area: compartido
created: 2026-12-22
updated: 2026-12-22
source: "Encargo 2026-12-21-tanda-ios-pulido-boleta-conciliador-y-aviso-prestamo (YAL-667), hallado en el gate"
---

# Una prueba de Compartido › Personas cae porque Ana queda fuera de la pantalla

`CompartidoSeccionPersonasUITests#test_people_cardNamesWhereYouShare` cae siempre (6 de 6, 22-dic-2026, iPhone 17 Pro,
iOS 27.3): no encuentra la tarjeta de Ana en 10 s.

Medido en el árbol de accesibilidad del fallo: salen Beto y Caro, y la segunda tarjeta ya toca la barra de pestañas. Por
encima están el globo de Yala IA y «Dividir una boleta». La lista es un `LazyVStack`: lo que no se ve no existe para la
prueba. Inferido, sin medir en la rama base: la prueba es del 26-nov y la cabecera creció después, con la mascota.

No es un fallo para quien usa la app: Ana aparece al desplazarse.

## Qué hacer

- Que la prueba se desplace hasta la tarjeta de Ana antes de leerla, sin perder el aserto de que sale una sola vez.

## Resolución (2026-12-22, YAL-698)

La prueba baja por la lista hasta la tarjeta de Ana y sigue comprobando que sale una sola vez.
