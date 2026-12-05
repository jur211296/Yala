---
id: 2026-12-04-gateway-d1-sin-reintento-en-attest-y-conector
status: done
priority: medium
area: "gateway, resiliencia"
created: 2026-12-04
updated: 2026-12-05
card: tablero-el-gateway-sigue-sin-reintentar-ante-una-rkvp
source: "revisión de escapes de diciembre 2026 (docs/verificacion/escapes/2026-12.md, propuesta F)"
---

# El gateway sigue sin reintentar ante una base de datos saturada en el attest, el conector y Comercios en común

Card del tablero (tablero-el-gateway-sigue-sin-reintentar-ante-una-rkvp): «El gateway sigue sin reintentar ante una base de datos saturada en el attest, el conector y Comercios
en común».

## Qué pasa

El 25-nov la base de datos de Cloudflare (D1) se saturó un momento. Una apertura de la app recibió tres errores del
servidor (YALA-GATEWAY-4). Dos PRs añadieron el reintento: primero la suscripción y después el correo del banco. El
resto del gateway sigue sin él. Medido el 4-dic con `git grep -E 'DB\.(prepare|batch)\('` sobre `origin/2.3.1`:

- `gateway/src/db.ts`: 13 sentencias, entre ellas `getAttestKey`, que corre en cada `/v1/attest/assert`
  (`gateway/src/attest/routes.ts:141`). Si D1 se satura, cada llamada firmada de la app falla con un 401 o un 5xx en
  lugar de esperar un instante.
- `gateway/src/connector/store.ts`: 11 sentencias (el conector de Claude y Grok).
- `gateway/src/comercios-comun/routes.ts`: 1.

Hoy esas rutas contestan con un error y no reintentan. Lo que pasa en la app es inferido, no visto en pantalla.

## Qué hacer

1. Pasar esas sentencias por `conReintentoD1` (`gateway/src/d1-reintento.ts`), como `mail/store.ts` y
   `sync/entitlement.ts`. Un batch que lee y escribe reintenta la secuencia entera.
2. Añadir la prueba que propone la revisión de escapes, si Jürgen dice que sí a la propuesta F: un vitest que recorra
   `gateway/src` y falle si un fichero con `DB.prepare(`/`DB.batch(` no pasa por el reintento. Los ficheros que queden
   pendientes van en una lista de excepciones que solo puede bajar.
3. Desplegar a staging y verificar con `gateway/test/d1-overloaded`.

## Resuelto (2026-12-05, lote nocturno C)

- **`db.ts`**: las 13 sentencias pasan por el reintento. 11 se envuelven en `db.ts`. Dos no
  (`getAccountEntitlementByOriginalTxn` y `bindAccountEntitlement`), a propósito: su único llamador, `vincular` en
  `sync/entitlement.ts`, ya reintenta la secuencia entera «leer → decidir → escribir», y envolverlas también daría
  3 × 3 intentos. `getAccountEntitlement` tiene los dos tipos de llamador: el attest usa la versión nueva
  `getAccountEntitlementConReintento`, y la secuencia sigue con la de siempre.
- **`connector/store.ts`**: las 11, una por una. Se reintenta la sentencia y no la secuencia de
  `enqueueConnectorDraft`: repetir la secuencia tras un paso ya hecho contaría el cupo dos veces o chocaría con su
  propia referencia.
- **`comercios-comun/routes.ts`**: la lectura de la edad del teléfono.
- **Pruebas**: `gateway/test/d1-overloaded/attest-conector-comercios.test.ts` (10 casos) sobre
  `envolverSaturable`, el mismo punto de inyección que `fakeD1Saturable.ts` puesto sobre el D1 del correo. Fallan sin
  el arreglo (8 de 10) y pasan con él.
- **Queda fuera**: el punto 2 (el vitest que recorre `gateway/src`, propuesta F, espera el sí de Jürgen) y el punto 3
  (desplegar a staging y verificar, lo hace Jürgen: `gateway/RUNBOOK.md`, «Pendiente (2026-12-05…)»).
- **Visto y no tocado**: si D1 se satura al guardar la key en `/v1/attest/register` o el contador en `/assert` y se
  agotan los reintentos, la ruta sigue respondiendo 401 `yala_attest_invalid` en vez de 503, porque el `try` que
  envuelve la verificación también envuelve la escritura. Cambiarlo es contrato con la app
  (`attest-gateway-reports-a-storage-failure-as-an-invalid-attestation`).
