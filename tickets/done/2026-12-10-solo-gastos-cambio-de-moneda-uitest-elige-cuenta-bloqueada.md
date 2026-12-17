---
id: 2026-12-10-solo-gastos-cambio-de-moneda-uitest-elige-cuenta-bloqueada
status: done
priority: low
area: "tests, accounts, solo-gastos"
created: 2026-12-10
updated: 2026-12-17
source: "gate de la sesión «Cuentas 2.4: cambio de divisa» (2026-12-10); el mismo rojo lo anotó la sesión «Cuentas 2.4: lista, formulario y widget» en su gate"
---
# La prueba del aviso de cambio de moneda con «Solo gastos» elige una cuenta cuya moneda está bloqueada

`YalaUITests/SoloGastosDecididas/SoloGastosDecididasUITests.swift`, `test_cambioDeMoneda_conSoloGastos_hablaDeLosGastos`,
cae en `No apareció «account_currency_link»` (línea 114). Medido el 2026-12-10 en dos ramas distintas de 2.4 (con el
cambio de divisa y con la lista y el formulario de cuentas), las dos sin tocar el bloqueo de la divisa.

**Causa (de la otra sesión, por el árbol de la pantalla en el fallo):** con la semilla `minimal`, «Cuenta Principal» tiene
transferencias entre cuentas, así que su moneda sale bloqueada y la fila del selector no está. El propio docblock del caso
lo contempla («si la semilla trae algo que bloquea el cambio, sale el aviso de bloqueo»), pero el caso exige la fila.

**Arreglo propuesto:** que la prueba use una cuenta sin transferencias. Ya existe una sembrada para el cambio de divisa:
`-uitest-seed-cambio-divisa` crea «PRUEBA-Cambio de divisa» (432 gastos, sin transferencias ni grupos). Con cuentas 2.4 la
fila abre la hoja de la cuenta y el formulario se abre con «Editar» (`account_detail_edit`).

**Hecha cuando:** el caso pasa en el simulador con la semilla nueva y su aserción sobre «gastos de esta cuenta» se
comprueba de verdad (no sale por el aviso de bloqueo).

## Cierre (2026-12-17)

La prueba usa «PRUEBA-Cambio de divisa» (`-uitest-seed-cambio-divisa`). Pasa en el iPhone 17 Pro y comprueba el aviso
«Los gastos de esta cuenta se verán en USD», no el de bloqueo.
