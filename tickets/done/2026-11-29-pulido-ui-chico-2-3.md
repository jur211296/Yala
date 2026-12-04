---
id: 2026-11-29-pulido-ui-chico-2-3
status: done
priority: low
area: "voz, foto, grupos, estadisticas, l10n"
created: 2026-11-29
updated: 2026-11-29
source: "encargo 2026-11-29-pulido-ui-chico-2-3 (pendientes de los PR de Compartido estándar, Esto leí y Sankey)"
---

# Pulido chico de 2.3

Cinco arreglos chicos que quedaron anotados en cierres recientes:

1. Botón «Compartido» en la lista de varios borradores de Voz y Foto, con la misma hoja Grupo | Persona y el mismo resultado que «Ver todo».
2. Borrar los textos de «Grupo» que quedaron sin uso al retirar «Grupo» del + (`bandejaChipGrupo.*`, `panel.fabGroup`, la hoja «primero crea un grupo», `inbox.convertToShared`), en los 16 idiomas.
3. Chip «Cuenta Principal» entero en el iPhone SE en la tarjeta de lo leído.
4. Yala IA no tapa «Ver menos −» del Sankey de Distribución.
5. La foto de Grupos no corta la nota en el SE (misma regla de altura que «Esto leí»).

## Hecho cuando

Cada punto verificado en el simulador (SE para 3 y 5) con captura de antes y después, pruebas nuevas en verde y la paridad de idiomas en verde.

## Resolución (2026-11-29)

Medido en el simulador iPhone SE (iOS 27.2) antes y después, con `YalaUITests/PulidoUIChico23/PulidoUIChico23UITests`
(capturas en `capturas/antes-*` y `capturas/despues-*`):

1. La fila desplegada de la lista de varios lleva «Compartido» arriba de la descripción, como «Ver todo», y abre la
   hoja Grupo | Persona. La lista pasa lo elegido a quien presenta la hoja (Foto y Voz), que lo convierte con su flujo
   de siempre. Plegada, la fila no lleva botón: la nota y el monto ya llenan la fila del SE. Sin el cambio, la prueba cae.
2. Fuera `BandejaChipGrupo.strings` (16 idiomas), `BandejaChipGrupoTexto.swift`, `panel.fabGroup`,
   `groups.d13.fab.noGroupsTitle` e `inbox.convertToShared` con sus accesores. Ninguna tenía uso (`git grep`).
3. En la base el chip sí se cortaba en el SE («Cuenta Princi…»; la etiqueta de VoiceOver va entera y no lo delataba).
   Ahora, si «Hoy · Cuenta · #» no cabe entero en una línea, la cuenta baja a la suya debajo. En un iPhone grande no cambia.
4. «Ver menos −» pasa a la izquierda bajo el Sankey: a la derecha quedaba bajo el botón flotante (+ y Yala IA) en
   cualquier posición del scroll que lo dejara abajo. Sin el cambio, la prueba cae.
5. A tamaño normal la foto de Grupos ya cabía en el SE; con texto XXL la nota quedaba cortada. Usa ahora la media altura
   de «Esto leí» (`estoLeiPartial`): con XXL entra entera; a tamaño normal la hoja sale algo más alta.
