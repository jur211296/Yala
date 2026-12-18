---
id: 2026-12-17-web-app-escritura-directa-5-planificacion
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-17
card: YAL-577
source: encargo 2026-12-17-web-app-escritura-directa-5-planificacion (parte 5 de 9 de la escritura directa en Yala web)
---
# Yala web, escritura directa 5/9: presupuestos, metas de ahorro y pagos planificados

Desde la web se crean, editan y borran presupuestos, metas de ahorro y pagos planificados, directo en la nube y sin el
iPhone. En una meta también se agrega y se retira dinero. El iPhone lo baja en su siguiente sincronización.

## Qué quedó

- **Worker** (`webapp/src/worker/escrituraPlanificacion.ts`, registrado en `rutasEscritura.ts`): `POST
  /api/presupuestos/guardar` y `/borrar`, `/api/metas/guardar` y `/borrar`, `/api/pagos/guardar` y `/borrar`, sobre las
  seis funciones de planificación de web6_01. Y la lectura `GET /api/planificacion/editable?tipo=presupuesto|meta|pago`
  (`rutas.ts`). Mandan solo lo que cambió.
  - Presupuesto: el grupo de coherencia `budget` (límite, divisa, naturalezas, subcategorías, cuentas, etiquetas) viaja
    entero cada vez que cambia una de sus columnas, con lo que ya tenía la fila en las demás. Período semanal, mensual,
    anual o con fechas propias (los dos días, el final no antes del inicial). Al crear, lo que pone la app.
  - Meta: objetivo positivo, fecha opcional, monto al mes, color y cuentas; la divisa sale de la primera cuenta al crear.
    «Agregar» y «Retirar» añaden un movimiento a `movements_raw` como `MetasServicio.mover` (céntimos con signo, en la
    divisa de la cuenta), con el tope de la app: lo sin asignar de la cuenta o lo que la meta tiene ahí. Una historia que
    no se lee no se reescribe.
  - Pago: el grupo `split` viaja entero al cambiar el monto. Una vez, o cada N días/semanas/meses/años desde una fecha,
    hasta otra opcional; día del mes, día de la semana y mes y día del año salen de la fecha. Pagos de Grupos, préstamos
    y ventas en cuotas: `no_permitido` (se cambian en el iPhone).
  - Borrar: las funciones de tombstone.
- **Página**: «Nuevo presupuesto», «Nueva meta» y «Nuevo pago» arriba de cada lista; en el detalle, «Editar» y «Borrar»
  (segundo toque) y, en una meta, «Agregar» y «Retirar». Piezas nuevas en `formulario.tsx`/`.css`: cápsulas de varias
  opciones, segmentado y botón de borrar. Diseño con referencias de Mobbin (Bonsai «Set Budget», Expensify, Contra).
- **Textos**: nuevos en los 16 idiomas; fuera las notas que decían que crear o cambiar se hace en el iPhone.
- **Pruebas**: `webapp/test/escritura-personal/planificacion.test.ts` (29) y la lista de rutas de `base.test.ts`.
  Recorrido en local con la nube falsa: crear, editar y borrar un presupuesto; agregar a una meta y crear otra; crear y
  editar un pago.

## Pendiente fuera de este ticket

- Aplicar `webapp/supabase/web6_01_escritura_personal.sql` y desplegar el Worker (Dan). Hasta entonces todo guardado
  responde «Guardar desde la web todavía no está activado».
- **Apartado inicial** al crear una meta (`initial_allocations_raw`) y **«Usar»** el dinero de una meta: siguen en el
  iPhone. Tras crear, se aparta con «Agregar».
- Alertas, favorito y regla de límite de un presupuesto, y logo, aviso y días antes de un pago: no están en el formulario
  web; se conservan como estén.
