---
id: 2026-12-29-paridad-importar-sin-descuadrar-1
status: done
priority: high
area: "web, records"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Importar.tsx
  - webapp/src/client/app/importarArchivo.ts
  - webapp/src/worker/importar.ts
---
# Paridad app y web: Importar un archivo de Yala sin descuadrar tus cuentas (1 de 2)

**Qué gana la persona.** Un archivo exportado del iPhone entra en la web con el mismo resultado: saldo inicial, devoluciones y transferencias.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-importar-sin-descuadrar-1`: ahí está cada diferencia con su captura.

## Arreglos

### El saldo inicial de un archivo de Yala entra en la web como un ingreso (REG-01, alta)

- **En el iPhone:** La fila de saldo inicial se convierte en el saldo inicial de su cuenta (y los ajustes de saldo, en ajustes). La vista previa lo dice.
- **En la web:** La fila entra como un ingreso normal sin categoría. Lo mismo pasa con los ajustes de saldo.
- **Ejemplo, y prueba de cierre:** Archivo exportado por la app con un saldo inicial de S/ 5,000.00: en la app no suma a los ingresos; en la web suma S/ 5,000.00 de ingresos.
- **Arreglo:** Reconocer el tipo «saldo inicial» y «ajuste»: crearlos como tales o, como mínimo, no dejarlos entrar y decirlo.
- **Nota:** Comprobado ejecutando la función de la web con esa fila: sale importe 5000 y sin error.
- **Código iPhone:** `Yala/Utils/TransactionCSVImportService.swift:1130`, `Yala/App/Views/Import/ImportPreviewSheet.swift:159`
- **Código Web:** `webapp/src/client/app/importarArchivo.ts:354`, `webapp/src/client/app/importarArchivo.ts:438`, `webapp/src/client/app/importarArchivo.ts:458`

### Una devolución importada en la web entra como un gasto más (REG-02, alta)

- **En el iPhone:** Una devolución (positiva dentro de una categoría de gasto) conserva su signo y resta del gasto.
- **En la web:** Como el archivo dice que es un gasto, la web le pone el signo menos y la suma al gasto.
- **Ejemplo, y prueba de cierre:** Devolución de S/ 20.00 en Restaurantes exportada por Yala: la app la importa como +20.00; la web, como -20.00. El gasto queda S/ 40.00 más alto.
- **Arreglo:** Respetar el signo del archivo cuando el tipo lo escribió Yala y el importe ya trae signo; usar el tipo solo si todos los importes vienen en positivo.
- **Nota:** La web, comprobada ejecutando su función. La app, leída en el código: exporta la devolución como gasto con importe positivo y al importar respeta el signo; no ejecutada.
- **Código iPhone:** `Yala/Utils/TransactionCSVImportService.swift:1132`
- **Código Web:** `webapp/src/client/app/importarArchivo.ts:443`

### Las transferencias de un archivo no entran en la web (REG-03, alta)

- **En el iPhone:** Entran y se emparejan solas: por la pareja que trae el archivo, por día e importe o con cambio de moneda. Avisa de las que quedan sueltas.
- **En la web:** Todas las filas de transferencia quedan fuera, en «no entran».
- **Ejemplo, y prueba de cierre:** Archivo con una transferencia de S/ 500.00 de BCP a Interbank: la app mueve los dos saldos; la web no importa ninguna de las dos filas y los saldos quedan S/ 500.00 desviados.
- **Arreglo:** Portar el emparejado de la app y crear la transferencia con sus dos patas.
- **Código iPhone:** `Yala/App/Logic/ImportTransferPairingLogic.swift:15`, `Yala/App/Views/Import/ImportPreviewSheet.swift:152`
- **Código Web:** `webapp/src/client/app/importarArchivo.ts:459`, `webapp/src/client/app/importarArchivo.ts:425`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-822)

- **REG-01.** El saldo inicial del archivo fija el de su cuenta y no suma a los ingresos. Uno por cuenta: el mismo no se repite y otro distinto no se pisa, con aviso. Los ajustes de saldo entran como ajustes cuando la nube tenga web9_03; hasta entonces quedan fuera y se dice.
- **REG-02.** Una devolución exportada por Yala conserva su signo: +20.00 en Restaurantes. En el archivo de un banco, el tipo pone el signo salvo que la mayoría de los gastos ya vengan en negativo.
- **REG-03.** Las transferencias se emparejan con las reglas de la app y se guardan con sus dos partes. Una sin su otra parte entra con web9_03; hasta entonces queda fuera y se dice.
- **Pruebas.** `webapp/test/paridad-importar-conciliar/importar.test.ts` y `YalaTests/ParidadImportarConciliar/ParidadImportarTests.swift`, con los ejemplos de este ticket.
- **Despliegue.** Dan aplica `webapp/supabase/web9_03_paridad_importar_conciliar.sql`. La web sale con la 2.4.
