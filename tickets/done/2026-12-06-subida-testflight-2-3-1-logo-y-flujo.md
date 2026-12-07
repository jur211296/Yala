---
id: 2026-12-06-subida-testflight-2-3-1-logo-y-flujo
status: backlog
area: release
priority: high
created: 2026-12-06
card: tablero-subida-de-yala-2-3-1-a-testflight-con-el-n0zq
---

# Subir Yala 2.3.1 (4) a TestFlight con el logo y Flujo de caja

## Qué espera

La subida se frenó el 6-dic a las 21:15 (Lima): falta el despliegue del logo del catálogo en Modo Nube.
Producción no tiene `scheduled_payments.brand_logo_id` y los dos gateways anuncian v13 (el repo, v14).

Lo despliega Dan con la entrada g41_01 de `docs/RUNBOOK-staging-ddl.md`. Después se relanza la subida;
el inventario medido está en `docs/qa/testflight-2-3-1-logo-y-flujo/inventario.md` (siguiente build: 4).
