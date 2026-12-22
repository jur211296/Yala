---
id: repeated-group-share-stays-when-the-group-is-not-on-this-phone
status: backlog
priority: low
area: "groups, inbox"
created: 2026-12-22
updated: 2026-12-22
source: "revisor con checklist de la card YAL-123; inferido leyendo código, NO reproducido"
---

# En un teléfono sin el grupo, aprobar un gasto de grupo repetido lo sigue contando dos veces

## El síntoma, en lenguaje de usuario

Dos teléfonos con la misma cuenta apuntaron el mismo gasto de grupo que pagó otra persona. En un tercero, que recibe mis
registros por iCloud pero no tiene ese grupo (sin sesión de Grupos, o el grupo aún no bajó), apruebo su categoría y mi parte
sigue contada dos veces.

## Lo que pasa

`DraftService.reconcileRepeatedShare` (card YAL-123) concilia pasando el puente, y el puente necesita el gasto, el grupo y mi
miembro. Sin ellos sale sin conciliar: una pata queda clasificada y la otra, sin categoría. La Bandeja ya funde los borradores
gemelos (card YAL-442), así que no queda otro borrador que lo concilie después. Se cura solo cuando el puente vuelve a pasar
por ese gasto en un teléfono que tenga el grupo.

## El otro caso con el mismo final

La Bandeja funde los dos borradores, apruebo el único que queda y la segunda pata llega DESPUÉS por la sincronización: ya no hay
borrador que la concilie y se queda repetida hasta el siguiente re-puente. Aquí el grupo sí está en el teléfono.

## Qué hay que decidir

- **A** · Conciliar sin el puente: fundir las patas del mismo gasto, cuenta de «Grupos», divisa e importe, conservando la que
  lleve etiquetas o categoría. Corrida tras cada sincronización, cubre también el segundo caso.
- **B** · Dejarlo: pide dos teléfonos en carrera y, además, un tercero sin el grupo o una pata que llegue tarde.
