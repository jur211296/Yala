---
id: 2026-12-29-web-grupos-staging-503
status: backlog
priority: high
area: "web, groups, gateway"
created: 2026-12-29
updated: 2026-12-29
source: Encontrado en la auditoría de paridad app y web (YAL-820).
---
# Yala web: Grupos no carga en staging

**Qué ve la persona.** En la web de staging, la pantalla de Grupos no carga. Las otras siete lecturas probadas con la misma sesión (panel, estadísticas, presupuestos, cuentas, metas, cuotas y bandeja) responden bien.

**Medido el 29-dic-2026.** `GET /api/grupos` devolvió 503 `{"error":"grupos_no_disponible","motivo":"upstream"}` cuatro veces de cuatro, con las dos cuentas de prueba. Por eso fallan dos e2e.

**Dónde nace.** Ese motivo solo sale de `gateway/src/web/groupsReader.ts` (líneas 81 y 135). La causa no se midió.

**Sin comprobar.** Si pasa también en producción. Es lo primero que hay que mirar.

**Listo cuando** `/api/grupos` responde 200 con las dos cuentas en staging y las dos e2e pasan.
