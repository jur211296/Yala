---
id: 2026-12-11-precio-y-tea-x100-al-editar-cuotas
status: done
priority: very-high
area: "cuotas, ventas-en-cuotas, prestamos"
created: 2026-12-11
updated: 2026-12-11
source: "barrido QA 2.4 parte B (docs/qa/barrido-2-4-build-1/parte-b/informe.md, hallazgos 1 y 2) · encargo 2026-12-11-arreglo-precio-y-tea-x100-al-editar"
---

# Editar una venta o compra en cuotas multiplicaba el precio o la TEA por 100

**Qué le pasaba a quien usa la app.** Con el teléfono en una región que usa punto para los miles (España, Brasil,
Argentina, Colombia, Chile, Alemania, Italia…), abrir «Editar» en una venta en cuotas y guardar sin tocar el precio lo
guardaba ×100 (S/ 1.000 → S/ 100.000). En una compra en cuotas con intereses pasaba lo mismo con la TEA (65 % → 6.500 %),
y las cuotas se recalculaban con esa tasa. En Perú, EE. UU. o Francia no pasaba.

**Causa.** Los editores rellenaban el campo con `String(format: "%.2f", locale: en_US_POSIX)` («1000.00») y al guardar lo
leían con `AmountInputHelper.parseDecimal`, que usa la región del teléfono y toma el punto por separador de miles.

**Arreglo.** `MontoEditableLocal.texto(_:)` (`Yala/App/Logic/Helpers/`) escribe el valor con el decimal de la región, sin
miles y con dígitos latinos: es la inversa exacta de la lectura. Lo usan los tres editores que tenían el molde: venta en
cuotas (precio), compra en cuotas (TEA) y préstamo del banco (monto, TEA y cuota del banco; mismo fallo, no reportado).
En Perú el campo sigue saliendo «1000.00».

**Pruebas.**
- `YalaTests/ArregloX100AlEditar/MontoEditableLocalTests`: ida y vuelta (guardar → abrir para editar → guardar sin
  tocar) de precio y TEA en es-PE, en-US, es-ES, pt-BR, de-DE, es-AR, es-CO, fr-FR, de-CH e it-IT; el valor no cambia.
  Cableado: ningún editor de cuotas vuelve a rellenar con formato POSIX. Mutante (el helper devuelve el texto POSIX):
  la ida y vuelta cae en es-ES, pt-BR, de-DE, es-AR…
- Simulador, iPhone 17 Pro con región es_ES, conductor XCUITest temporal (no se commitea): venta de 1000 → el campo al
  editar dice «1000,00», cuota 166,67 y el detalle sigue en 1000,00 tras guardar; compra de 1200 al 65 % → la TEA dice
  «65,00» al editar y al reabrir tras guardar, la cuota no cambia (230,87). Con el mutante, el campo decía «1000.00» y
  la cuota 16.666,67.

**Fuera, con el mismo molde (encontrado, sin tocar):** saldo inicial al editar una cuenta (`AccountFormViewModel`,
`balanceText`) y el monto de un borrador al abrir Nuevo registro (`NewTransactionViewModel.amountString`) se rellenan con
`String(format: "%.2f")` y se leen con la región. Inferido del código, sin conducir. Cards:
https://linear.app/yala-pe/issue/YAL-381 (saldo inicial) y https://linear.app/yala-pe/issue/YAL-382 (borrador).

**Decisión de Jürgen (11-dic-2026, 12:25):** la build 1 de 2.4 subió a TestFlight con estos dos fallos conocidos; el
arreglo va en la build 2. Cards: https://linear.app/yala-pe/issue/YAL-10 (venta) y https://linear.app/yala-pe/issue/YAL-11 (compra).
