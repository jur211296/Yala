---
id: 2026-12-03-solo-gastos-lote-a-cuentas-sin-saldos
status: done
priority: high
area: solo-gastos
created: 2026-12-03
updated: 2026-12-03
source: encargo 2026-12-02-solo-gastos-a-cuentas-sin-saldos (lote A de la auditoría 2.4: R3, R4, K3 y C4)
card: tablero-solo-gastos-lote-a-cuentas-sin-saldos-ed-9tbd
---

# «Solo gastos»: crear y editar una cuenta sin saldos

## Qué cambia para quien usa el modo

- **Editar cuenta** ya no enseña «Ajuste», «Nuevo saldo», el signo ni «Sumar en Tu dinero hoy». En su lugar,
  «Gastado hasta hoy» (solo lectura, con «Desde el <primer gasto> · Este mes: <monto>») y «Agregar un gasto que
  faltó», que abre Nuevo registro con la cuenta puesta.
- **Nueva cuenta**: el asistente va en 4 pasos, sin el del saldo ni su fila en el resumen; el formulario no pide
  «Saldo inicial» (la cuenta nace en 0). El paso de la moneda dice «Es la moneda en la que anotas sus gastos.».
- **Hoja de la cuenta y Tendencias**: el título es «Gasto por día / semana / mes / año» según la agrupación, y la
  barra de gastos va entera (antes se escalaba contra los ingresos ocultos).
- Sin el modo, nada cambia.

## Evidencia

- Capturas: `capturas/solo-gastos-cuentas/antes.png` y `despues.png`.
- Pruebas: `YalaTests/SoloGastosCuentas` (lógica y cableado) y `YalaUITests/SoloGastosCuentas` (7 casos, cada uno
  con su gemelo sin el modo, más el borrador del gasto que faltó).

## Hallazgos que salieron (ticket propio)

- `2026-12-03-solo-gastos-primeros-pasos-pregunta-el-saldo`
- `2026-12-03-solo-gastos-editar-cuenta-otras-divisas`
- `2026-12-03-solo-gastos-aviso-cambio-de-divisa-nombra-el-saldo`
