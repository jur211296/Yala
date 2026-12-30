---
id: 2026-12-29-paridad-importar-crear-lo-que-falta-1
status: done
priority: medium
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Importar.tsx
  - webapp/src/client/app/importarArchivo.ts
  - webapp/src/worker/importar.ts
---
# Paridad app y web: Importar: crear lo que falta y deshacer (1 de 2)

**Qué gana la persona.** La web crea cuentas y categorías nuevas, y deja deshacer la importación.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-importar-crear-lo-que-falta-1`: ahí está cada diferencia con su captura.

## Arreglos

### La web no crea las cuentas ni las categorías que faltan (REG-55, media)

- **En el iPhone:** Crea las cuentas nuevas del archivo (dejando elegir cuáles) y, con «Crear categorías nuevas», también las categorías y subcategorías.
- **En la web:** Una fila con una cuenta que no tienes no entra.
- **Ejemplo, y prueba de cierre:** Archivo con 7 cuentas cuando solo tienes 2: la app propone crear 5; la web deja fuera todas sus filas.
- **Arreglo:** Proponer crear las cuentas que faltan y añadir el interruptor de categorías.
- **Código iPhone:** `Yala/App/Views/Import/ImportPreviewSheet.swift:269`, `Yala/App/Views/Import/ImportIntroSheet.swift:346`, `Yala/App/Logic/ImportAccountResolver.swift:45`
- **Código Web:** `webapp/src/client/app/importarArchivo.ts:462`

### En la web no se puede deshacer una importación (REG-57, media)

- **En el iPhone:** «Deshacer importación» durante 24 horas, desde el resultado o desde la hoja.
- **En la web:** No existe, y tampoco se puede borrar en lote.
- **Ejemplo, y prueba de cierre:** Importar 300 filas en la cuenta equivocada: en la app se deshace con un toque; en la web hay que borrar 300 registros uno a uno.
- **Arreglo:** Guardar los ids importados y ofrecer deshacerlo 24 horas.
- **Código iPhone:** `Yala/App/Views/Import/ImportIntroSheet.swift:246`, `Yala/App/Views/Import/ImportIntroSheet.swift:277`
- **Código Web:** `webapp/src/client/app/Importar.tsx:205`

### La web importa 2,000 filas y 5 MB como máximo (REG-59, media)

- **En el iPhone:** Sin tope.
- **En la web:** Más de 2,000 filas o de 5 MB no se leen: pide partir el archivo.
- **Ejemplo, y prueba de cierre:** Historial de 3,000 filas: entra entero en la app; en la web hay que partirlo en dos.
- **Arreglo:** Subir el tope: ya se guarda por lotes de 25.
- **Nota:** No encontré ningún tope en el lector de la app.
- **Código iPhone:** `Yala/Utils/TransactionCSVImportService.swift:403`
- **Código Web:** `webapp/src/client/app/importarArchivo.ts:21`, `webapp/src/client/app/importarArchivo.ts:23`, `webapp/src/client/app/Importar.tsx:140`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-865)

La web propone crear las cuentas que el archivo nombra y no existen; con el plan gratis lleno se eligen cuáles. «Crear categorías nuevas» crea
categorías y subcategorías. La importación se puede deshacer durante 24 horas desde el resultado o desde la hoja: borra los registros y lo que
creó si nada más lo usa. Entran archivos de hasta 20,000 filas y 20 MB. Pruebas: `webapp/test/paridad3-exportar-importar/importar.test.ts`.
