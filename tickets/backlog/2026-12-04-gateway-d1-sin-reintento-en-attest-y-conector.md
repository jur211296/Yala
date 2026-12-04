---
id: 2026-12-04-gateway-d1-sin-reintento-en-attest-y-conector
status: backlog
priority: medium
area: "gateway, resiliencia"
created: 2026-12-04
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
