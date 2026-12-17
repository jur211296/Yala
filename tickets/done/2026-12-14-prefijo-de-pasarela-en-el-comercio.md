---
id: 2026-12-14-prefijo-de-pasarela-en-el-comercio
status: done
priority: medium
area: bandeja
created: 2026-12-14
updated: 2026-12-15
source: Linear YAL-363 (https://linear.app/yala-pe/issue/YAL-363)
---
# El nombre del comercio sale con el prefijo de la pasarela

Un registro del 10-dic quedó «IZI* Beik Cafe» aunque el prompt le pide al modelo quitar los prefijos de pasarela.

## Cierre (2026-12-15)

- Se quitan de forma determinista, sin depender del modelo, en el gateway (`read.ts`, `merchantName`) y en la app
  (`BandejaIALogica.nombreValido` y la descripción del borrador del correo del banco, `BankEmailDraftLogic`).
- Una sola lista (`MerchantCanonicalizer.prefijosPasarela` y `PREFIJOS_PASARELA` del gateway), con prueba de paridad.
  Un prefijo solo cuenta con asterisco («IZI*», «PAY*»); «POS » solo al inicio y en mayúsculas. «Pago Efectivo»,
  «Mercado Pago», «Pos Hostal», «UBER *TRIP» y «RAPPI*RESTAURANTES» no se tocan. Si no queda nada con letras, el
  nombre se deja como estaba.
- `canonicalize` (memoria de comercios, gastos hormiga) no cambia. `rawMerchant` se guarda tal cual.
- Pruebas: `YalaTests/PrefijoPasarela/` y `gateway/test/prefijoPasarela/`.
- Fuera: los registros viejos no se migran. El cambio del gateway no está desplegado. `VisionNoteCleaner` tiene su
  propia lista de prefijos (sin asterisco, de lo que lee la cámara): unificarla queda para otro encargo.
