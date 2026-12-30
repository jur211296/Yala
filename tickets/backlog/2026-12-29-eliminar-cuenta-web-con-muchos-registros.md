---
id: 2026-12-29-eliminar-cuenta-web-con-muchos-registros
status: backlog
priority: low
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-29
source: Revisión del SQL de categorías (YAL-848).
toca:
  - webapp/supabase/web9_07_paridad_cuentas.sql
---
# Eliminar o convertir en la web una cuenta con unos 10.000 registros puede fallar siempre

**Qué le pasa a la persona.** Al eliminar (moviendo o borrando) o cambiar la moneda de una cuenta muy grande, la web da un error y reintentar no sirve. No se pierde nada: la operación se deshace entera.

**Por qué.** `web_personal_apply` (web6_01) toma un candado consultivo por fila, que dura hasta el final de la transacción. En un Postgres 17 local con `max_connections = 60`, 8.000 filas pasan y 12.000 dan `out of shared memory`. Medido con las funciones de categorías antes de su arreglo; en web9_07 se deduce, porque escribe con la misma función. El tope real depende de la configuración de Supabase.

**Arreglo.** El de web9_08: bloquear las filas con `for update` y escribirlas con `web_category_apply`, que no pide ese candado. En una migración nueva.

## Cómo se sabe que está listo

`webapp/test/paridad2-cuentas/sql/` mueve, borra y convierte 20.000 registros sin error.
