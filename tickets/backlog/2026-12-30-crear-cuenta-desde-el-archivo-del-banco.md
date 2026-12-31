---
id: 2026-12-30-crear-cuenta-desde-el-archivo-del-banco
status: backlog
priority: medium
area: "app, records"
created: 2026-12-30
updated: 2026-12-30
source: Encontrado al llevar al iPhone importar eligiendo columnas (YAL-885).
toca:
  - Yala/App/Logic/Importar24/Importar24Guardado.swift
  - Yala/App/Views/Import/ImportColumnsSheet.swift
  - Yala/Utils/ImportFileReader.swift
---

# Crear una cuenta desde el Excel del banco sigue pidiendo los nombres de columna de Yala

## Qué pasa

Desde el 30-dic-2026, Importar registros pregunta qué columna es cada dato y acepta el Excel del banco. **Crear una cuenta a partir de un archivo** usa otro camino (`Importar24Guardado.leerTabla`) que lee con los nombres fijos `date`, `amount`, `currency`, `category` y `subcategory`: el mismo Excel que Importar acepta, ahí se rechaza.

**Ejemplo, y prueba de cierre:** un Excel con «Fecha», «Descripción» e «Importe» crea la cuenta con sus movimientos, igual que se importa.

**Arreglo:** enseñar `ImportColumnsSheet` en ese camino y pasar lo elegido a `readTable(from:columns:)`. Falta decidir la moneda de la cuenta nueva cuando el archivo no la trae: hoy sería la principal.

## También visto

Con una columna de cuenta, una fila que la trae vacía entra en la web en la cuenta elegida por defecto; en el iPhone se deja fuera y se lista entre las no leídas. No se cambió: es otra diferencia de paridad.
