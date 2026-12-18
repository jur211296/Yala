---
id: 2026-12-17-web-app-escritura-directa-2-movimientos
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-17
card: YAL-574
source: encargo 2026-12-17-web-app-escritura-directa-2-movimientos (parte 2 de 9 de la escritura directa en Yala web)
---
# Yala web, escritura directa 2/9: registrar, editar y borrar registros

Desde la web se registran gastos, ingresos y transferencias directo en la nube personal, sin pasar por la Bandeja del
iPhone, y desde Registros se editan o eliminan con confirmación. Saldos y listas se refrescan al momento.

## Qué quedó

- **Worker** (`webapp/src/worker/escrituraMovimientos.ts`, registrado en `rutasEscritura.ts`): `POST /api/movimientos/crear`,
  `/editar` y `/borrar`. Signo como la app, grupo `money` entero con la tasa del día UTC, transferencia como par atómico
  (`web_create_transfer`) con las subcategorías de transferencia, borrado con lápida (una transferencia se va entera).
- **Página**: la hoja «Nuevo registro» con Gasto, Ingreso y Transferencia («De la cuenta», «A la cuenta» y «Llegan»
  cuando las divisas difieren), Guardar y «Guardar y registrar otro»; Registros con Editar y Eliminar en el detalle.
- **Límites a propósito**: de una transferencia solo cambian la nota y la fecha, y la fecha solo si las dos patas están en
  tu divisa (cambiar de día una pata en otra divisa pediría reescribir su conversión, que la base no deja). Gastos de
  grupo no se tocan; ajustes de saldo solo se eliminan. Las etiquetas las acepta el Worker pero la hoja aún no las pide.
- **Pruebas**: `webapp/test/escritura-personal/movimientos.test.ts` (16) y la de rutas de `base.test.ts`.

## Pendiente fuera de este ticket

- Aplicar `webapp/supabase/web6_01_escritura_personal.sql` y desplegar el Worker (Dan). Hasta entonces guardar responde
  «Guardar desde la web todavía no está activado».
- Mover de día una transferencia en dos pasos (dos llamadas): si la segunda falla, las patas quedan en días distintos.
  Lo cierra una función SQL que mueva las dos a la vez, en la parte que toque el SQL.
