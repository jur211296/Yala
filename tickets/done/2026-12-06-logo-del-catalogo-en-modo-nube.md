---
id: 2026-12-06-logo-del-catalogo-en-modo-nube
status: done
priority: medium
area: "scheduled-payments, cloud-sync"
created: 2026-12-06
updated: 2026-12-06
card: tablero-el-logo-del-catalogo-elegido-a-mano-en-u-h04m
source: "hallazgo h-1e55dbe85f (bandeja de Frank, 6-dic 17:56)"
---

# En Modo Nube, el logo del catálogo elegido a mano no llega a tus otros dispositivos

Si eliges a mano el logo de un comercio del catálogo para un pago planificado (o «Sin logo»), en Modo Nube tu otro
dispositivo no lo ve: el servidor no tiene dónde guardarlo. Por iCloud sí viaja (`CD_brandLogoID`). La foto propia ya
viaja desde la v7 (`custom_logo_ref`).

## Hecho cuando

`scheduled_payments.brand_logo_id` existe en el servidor (migración preparada, sin desplegar), el manifest sube a v14 y
la app emite y aplica la columna solo desde la v14, con tests unitarios.

## Resolución (2026-12-06)

- Servidor preparado y **no desplegado**: `qa/cloud/g41_01_*` (migración, marcha atrás y script `state|apply|rollback`),
  `capability_manifest.json` v14 (`since: 14`, `safe`), DDL de staging y runbook con el orden para Dan: migración en
  staging y producción, luego Worker v14 en los dos gateways.
- App: `SyncCapability.brandLogoSince = 14`; emisión y aplicación solo desde la v14; con un Worker v13 el cambio se apunta
  por pago (también al volver a automático) y se reemite solo con esa columna al subir.
- **Lo que no era un molde**: la 2.3 ya guardaba `brandLogoID` sin apuntar nada. Al subir a v14 se reemite también el pago
  con logo cuyo reloj por campo no tiene `brand_logo_id` (el servidor nunca lo recibió); si no, la re-bajada desde 0 traía
  NULL y borraba el logo elegido. Lo cazó el revisor con checklist. Un valor bajado de otro teléfono v14 ya tiene reloj y
  no se reemite.
- La foto propia no se toca: el que llega no suelta `customLogoData` y al pintar la foto gana.
- Tests: `YalaTests/LogoCatalogoNube/LogoCatalogoNubeSyncTests` (12 casos), `AccountLineSyncTests` y el gateway a v14.
  `PagoLogoPropioSyncTests.emission_neverCarriesThePhotoItself` compara ahora contra las columnas hasta la v7.
- Residual: si dos teléfonos guardaron en la 2.3 logos distintos para el mismo pago, al subir a v14 gana el último en
  reemitir (antes de la v14 no había otra fuente).
