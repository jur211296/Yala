---
id: 2026-12-29-paridad-importar-sin-descuadrar-2
status: done
priority: medium
area: "web, app, records"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/Utils/TransactionCSVImportService.swift
  - webapp/src/client/app/Importar.tsx
  - webapp/src/client/app/importarArchivo.ts
  - webapp/src/worker/importar.ts
---
# Paridad app y web: Importar un archivo de Yala sin descuadrar tus cuentas (2 de 2)

**Qué gana la persona.** Un archivo exportado del iPhone entra en la web con el mismo resultado: saldo inicial, devoluciones y transferencias.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-importar-sin-descuadrar-2`: ahí está cada diferencia con su captura.

## Arreglos

### La web pierde etiquetas, hora, tipo de cambio y necesidad al importar (REG-54, media)

- **En el iPhone:** Los lee si el archivo los trae; las etiquetas que no existen se crean.
- **En la web:** Solo guarda fecha, monto, nota, moneda, cuenta y categoría. La hora queda a mediodía.
- **Ejemplo, y prueba de cierre:** Exportar en la app y volver a importar en la web: «Cena» con la etiqueta «viaje» a las 21:30 vuelve sin etiqueta y a las 12:00.
- **Arreglo:** Leer esas columnas del archivo de Yala y mandarlas al guardar.
- **Código iPhone:** `Yala/Utils/TransactionCSVImportService.swift:1199`, `Yala/App/Logic/ImportRecordFieldsLogic.swift:33`
- **Código Web:** `webapp/src/client/app/importarArchivo.ts:196`, `webapp/src/worker/importar.ts:161`

### Una fila con categoría desconocida entra en la web y en la app no (REG-56, media)

- **En el iPhone:** Sin «Crear categorías nuevas», la fila no entra y se dice por qué. Categoría y subcategoría son obligatorias.
- **En la web:** Entra sin categoría y avisa de cuántas son. La categoría es opcional.
- **Ejemplo, y prueba de cierre:** Fila «Mascotas › Veterinario» sin esa categoría: 0 registros en la app, 1 sin categoría en la web.
- **Arreglo:** Decidir una sola regla. La de la web es más amable con archivos de bancos.
- **Código iPhone:** `Yala/Utils/TransactionCSVImportService.swift:1142`, `Yala/Utils/TransactionCSVImportService.swift:1188`
- **Código Web:** `webapp/src/client/app/importarArchivo.ts:456`, `webapp/src/client/app/Importar.tsx:380`

### Una fila en otra moneda que la cuenta se trata distinto (REG-60, media)

- **En el iPhone:** Con varias monedas pide a qué cuenta va cada una; si la cuenta es de otra moneda, la fila va a la línea de la tarjeta en esa moneda o no entra.
- **En la web:** Entra en la cuenta elegida con la moneda del archivo.
- **Ejemplo, y prueba de cierre:** Fila de USD 50.00 con la cuenta BCP en soles: la app no la mete en BCP; la web guarda USD 50.00 dentro de BCP.
- **Arreglo:** Preguntar la cuenta por moneda, o al menos avisar en la revisión.
- **Código iPhone:** `Yala/App/Views/Import/ImportIntroSheet.swift:173`, `Yala/Utils/TransactionCSVImportService.swift:1086`, `Yala/App/Logic/ImportAccountResolver.swift:113`
- **Código Web:** `webapp/src/client/app/importarArchivo.ts:442`, `webapp/src/client/app/importarArchivo.ts:463`

### Un año de dos cifras del siglo pasado se lee mal en la web (REG-63, baja)

- **En el iPhone:** «05/01/99» es 5 de enero de 1999.
- **En la web:** «05/01/99» es 5 de enero de 2099.
- **Ejemplo, y prueba de cierre:** «05/01/99»: 1999 en la app, 2099 en la web.
- **Arreglo:** Elegir el siglo que deje la fecha en el pasado.
- **Nota:** Ejecutado en la web. En la práctica ese registro queda fuera por ser futuro.
- **Código iPhone:** `Yala/App/Logic/ImportDateLogic.swift:123`
- **Código Web:** `webapp/src/client/app/importarArchivo.ts:279`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-822)

- **REG-54.** Vuelven las etiquetas (las que faltan se crean y las archivadas se reactivan), la hora, la tasa fija y la necesidad. Un valor que no se entiende deja la fila fuera con su motivo.
- **REG-56.** Decidido el 29-dic: una fila con una categoría que no existe entra sin categoría y se avisa cuántas son, en el iPhone y en la web. «Crear categorías nuevas» sigue igual en el iPhone.
- **REG-60.** Una fila va a una cuenta de su moneda, a la línea de la tarjeta en esa moneda o no entra. Sin columna de cuenta y con varias monedas, se elige una cuenta por moneda.
- **REG-63.** «05/01/99» es 1999. La web deja además importar registros de hace más de 10 años.
- **Pruebas.** `webapp/test/paridad-importar-conciliar/importar.test.ts` y `YalaTests/ParidadImportarConciliar/ParidadImportarTests.swift`, con los ejemplos de este ticket.
- **Despliegue.** Dan aplica `webapp/supabase/web9_03_paridad_importar_conciliar.sql`. La web sale con la 2.4.
