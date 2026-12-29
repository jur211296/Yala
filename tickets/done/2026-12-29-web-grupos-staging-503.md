---
id: 2026-12-29-web-grupos-staging-503
status: done
card: YAL-836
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

## Resolución (2026-12-29)

**Causa.** La web lee cada grupo con cinco funciones `groups_pull_rows_*`, y si falla una no enseña ninguno. `g37_01`, `g43_01` y
`prestamos_2_4` recrearon tres (grupos, gastos y pagos) con DROP + CREATE, que se lleva los permisos, y solo se lo
devolvieron al iPhone.

**Arreglo.** `webapp/supabase/web9_05_grupos_lectura_web.sql` devuelve el permiso, con su marcha atrás. Probado en un Postgres local
con las migraciones reales: reproduce el fallo, lo arregla y vuelve atrás (`webapp/test/grupos-lectura-web/sql/correr.sh`).
`permisos.test.ts` corre en cada PR y falla si una migración nueva recrea una de esas funciones sin devolverle el permiso.

**Falta aplicarlo.** Lo aplica Dan en staging y en producción; hasta entonces `/api/grupos` sigue en 503. Después, comprobar el 200 con las
dos cuentas de staging y las dos e2e. No hay que desplegar el gateway ni la web.
