---
id: 2026-12-05-tirones-2-3-1-verificar-en-testflight
status: backlog
priority: high
area: "rendimiento, release, testflight"
created: 2026-12-05
updated: 2026-12-05
source: "Pedido de Jürgen (5-dic, 07:48 Lima): verificar en el iPhone 14, con TestFlight y su cuenta real en la nube, que los arreglos de los tirones mejoraron Yala"
---

# Verificar los tirones de 2.3.1 en TestFlight con la cuenta real

## Estado (5-dic-2026, noche)

- **Hecho:** el «antes» en TestFlight 2.3.1 (1) con la cuenta real, toda la ruta y el reposo, en
  `docs/rendimiento-2-3-1/verificacion/` (informe, JSON por tramo y guiones para repetirlo).
- **Parado:** la build 2 no se subió. Producción de iCloud no tiene `CD_InboxDraft.CD_chosenGroupID` (lote D, el PR
  1337) y `pendingProductionDeploy` lo lista; el preflight frena la subida. Desplegarlo es de Dan con el OK de Jürgen.
  Checkpoint nocturno con card «Espera decisión».
- **Todos los PR de los tirones están en `2.3.1`** (el último, el 7, mergeado a las 20:54 Lima).

## Qué falta

1. Desplegar el campo a Producción (CloudKit Console), re-exportar `Cloudkit Schemas/yala-production.ckdb` y retirar
   la entrada de `pendingProductionDeploy`.
2. Subir 2.3.1 (2) con la receta de la build 1 y las notas de `docs/qa/testflight-2-3-1-build-2/`.
3. Actualizar el iPhone 14 desde TestFlight, medir el «después» con `scripts/medir.sh despues todo` y comparar con
   `scripts/comparar.py`. Si queda algo por arreglar, encargos con `toca:` acotado en esa misma carpeta.
