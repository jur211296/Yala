---
id: 2026-12-30-devoluciones-e-modelo-iphone
status: done
priority: high
area: "sync, transactions"
created: 2026-12-30
updated: 2026-12-31
source: Pieza 1, segunda mitad, de `implementar-devoluciones-de-gasto` (propuesta E, elegida por Jürgen el 30-dic-2026).
---
# Guardar y sincronizar en el iPhone la unión entre gastos y devoluciones

Sesión 3 de 15 de la cadena de devoluciones (YAL-920), sobre el contrato de `2026-12-30-devoluciones-e-nube` (YAL-919). La
persona aún no ve nada: el iPhone ya sabe guardar qué devoluciones son de qué gasto y pasarlo a sus otros teléfonos.

## Lo que hereda la siguiente sesión

- `TransactionItem.refundBagID: String?`. El gasto y todas sus devoluciones llevan el mismo UUID en texto; `nil` es «sin
  unión». Se compara tal cual, sin cambiar mayúsculas.
- Asignarlo y guardar basta: viaja solo por Modo Nube (`tx_items.refund_bag_id`, v20) y por iCloud (`CD_refundBagID`).
- Con un servidor v19 el valor se queda en el teléfono y su registro se apunta (`SyncCapability.suppressedRefundBags`),
  también al quitar la unión. Al llegar la v20 se manda solo esa columna de esos registros.
- Una página de un cliente anterior llega sin la columna y no borra la unión.
- Los importes, los saldos y los gastos de grupo no cambian.

## Resolución

Terminado el 2026-12-31. Pruebas en `YalaTests/DevolucionesEModelo/`: servidor v19 y v20, ida y vuelta entre dos teléfonos
simulados, edición desde una app anterior, relojes ilegibles y una base creada sin el campo.

**Falta desplegar (Dan), en `docs/RUNBOOK-staging-ddl.md`, «devoluciones_2_4»:**

1. El SQL y después el gateway, que ya venían de YAL-919. Hasta entonces la unión no sale del teléfono por Modo Nube.
2. **Paso de la release: `CD_refundBagID` en el esquema de iCloud, a Production, antes de subir a TestFlight.** Está en
   `pendingProductionDeploy` y `scripts/asc-preflight.sh` frena la subida mientras falte.

Sin probar: dos iPhones reales, que necesitan ese despliegue.
