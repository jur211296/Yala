---
id: 2026-11-28-cuenta-larga-se-corta-en-se-con-texto-grande
status: done
priority: medium
area: "accesibilidad, nuevo registro, ajustes"
created: 2026-11-28
updated: 2026-11-29
---
# A AX5 en el iPhone SE, un nombre de cuenta largo se cortaba

Hallazgo del lote «Arreglos 2.3 (1 de 3)» (28-nov-2026). Con el texto más grande (AX5) en el iPhone SE, «Cuenta Principal»
se quedaba en «Cuenta Prin…» en el chip de cuenta de «Esto leí» y en «Cuenta P…» en su fila de Ajustes › Cuentas
(«Cuenta corriente», debajo, en «Cuenta cor…»). VoiceOver lo leía entero.

## Qué se hizo (29-nov-2026)

- El chip compartido (`RecordValueChipLabel`, el de Nuevo registro, «Esto leí» y el grupo de la Bandeja) admite dos líneas
  con texto de accesibilidad; con el texto normal sigue en una.
- La fila de la cuenta en Ajustes › Cuentas: nombre y tipo admiten dos líneas con texto de accesibilidad (a esos tamaños la
  fila ya va apilada y crece). A tamaño normal, una línea, por lo de reordenar (auditoría UX 2.2, B8).

## Pruebas

`YalaUITests/ArreglosAvisosVaciarCorreoYCuentaLarga/CuentaLargaTextoGrandeUITests`, en el iPhone SE (3.ª gen.): a AX5 el
chip de «Esto leí» y el de Nuevo registro miden dos líneas y el nombre en Ajustes también; con el texto normal los chips
siguen en una línea y en una fila. Rojo en la base (chips de 60,5 y 74,5 pt, una línea) y mutante de Ajustes en rojo
(nombre de 63,5 pt). Capturas del antes y el después en la entrega.

## Encontrado, fuera de alcance

A AX5 en el SE, la fila de chips de Nuevo registro queda bajo la barra de «Guardar» y el formulario no se desplaza para
verla: ticket `2026-11-29-nuevo-registro-ax5-chips-bajo-la-barra-en-se`.
