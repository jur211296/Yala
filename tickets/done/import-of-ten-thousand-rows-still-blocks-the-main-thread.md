---
id: import-of-ten-thousand-rows-still-blocks-the-main-thread
status: done
priority: low
area: "import, performance"
created: 2026-11-22
updated: 2026-12-25
source: "lote 1 de Importar registros (2026-11-22), medición de `import-runs-twice-on-the-main-thread`"
---

# Importar 10.000 filas sigue parando la pantalla ~10 s

## Qué ve el usuario

Con 3.000 filas el import ya no se nota (vista previa 0,3 s, importar 1,4 s). Con 10.000, la vista previa tarda 0,8 s pero
«Importar» deja la pantalla quieta ~10 s.

## Evidencia (medido)

`ImportarLote1MedicionTests`, simulador: insertar 10.000 cuesta 10,6 s y guardar 1,1 s; 3.000 cuestan 1,1 + 0,3 s. Crece
más que lineal (inferido: la misma familia que `deleting-thousands-of-records-saves-slower-than-linear`, relaciones inversas
a-muchos al asignar cuenta, categoría y etiquetas).

## Por qué no se partió en tandas

El import inserta y guarda en el contexto principal sin suspenderse a propósito: el `rollback()` de un fallo solo puede
llevarse lo del import si nadie más escribe en medio, y un guardado ajeno a mitad (el motor de la nube guarda sus páginas)
dejaría medio import guardado. Partirlo exige un contexto propio para el import, un patrón que hoy no usa ningún servicio.

## Criterio de hecho

- [ ] Medido en el iPhone 14 con 10.000 filas.
- [x] Decidido si el caso lo justifica (el caso real de la auditoría tenía 2.749 filas).

## Medido el 2026-12-16 (lote L30)

La causa era la de borrar miles: la cuenta, la categoría, la subcategoría y las etiquetas se ponían fila a fila, y SwiftData
mantiene la lista de cada dueño con un coste que crece con el cuadrado. Ahora se ponen de una vez para todas las filas
(`RelacionesEnLote`). Con 10.000 filas «Importar» deja la pantalla quieta 2,6 s (antes 10,5 s); con 3.000, 0,9 s. Lo que
queda es la lectura y validación de las filas y el guardado único (~1 s), que sigue en el hilo principal por lo de arriba:
partirlo exige un contexto propio para el import. Queda abierto para decidir si 2,6 s con 10.000 lo justifican.

## Resuelto el 2026-12-25 (YAL-102)

Jürgen pidió el contexto propio. Detalle y medida en `importar-10000-sin-parar-pantalla.md`. La medida en el iPhone 14 no se
hizo: el motivo está en esa nota.
