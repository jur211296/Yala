---
id: 2026-12-09-subida-testflight-2-4-build-1
status: done
updated: 2026-12-11
area: release
priority: high
created: 2026-12-09
card: tablero-subir-testflight-2-4-build-1-si-el-barri-pcu8
---

# TestFlight 2.4 build 1 (subida)

## Cómo quedó

- El barrido dijo «sí» en la parte A y «no» en la parte B solo por los dos fallos ×100 al editar cuotas, que Jürgen
  decidió aceptar en la build 1 (11-dic).
- Inventario: los 26 PR con base 2.4 desde el #1413 están mergeados y dentro; las cards done tienen su PR dentro.
- Versión 2.4 (1) en el proyecto; App Store Connect da el 1 como siguiente número.
- Despliegues de 2.4 en producción hechos por Dan el 11-dic y re-medidos en solo lectura: esquema de iCloud (17 campos y
  `CD_SavingsGoal`, en los dos contenedores), las migraciones de Supabase de 2.4 y el Worker 18/5. Los `.ckdb` del repo, re-exportados y `pendingProductionDeploy` vacío.
- Inventario y notas en `docs/qa/testflight-2-4-build-1/`.
- Yala 2.4 (1) subida el 11-dic a las 13:19 y procesada (VALID) para el grupo interno, con «Qué probar» en es-MX.
