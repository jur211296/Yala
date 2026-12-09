---
id: groups-settlement-reminder-stale-clock
status: qa
priority: low
area: groups
created: 2026-09-07
updated: 2026-12-09
---

# El reloj del recordatorio de deuda no ve las ediciones ni los pagos retro-fechados

## Problema

El recordatorio de liquidación (`groups-settlement-reminder`, ya en `qa/`) mide «cuánto lleva
quieta esta deuda» con la última actividad entre las dos personas:
`SplitExpense.createdAt` para los gastos y `SplitSettlement.date` para las liquidaciones. Esa
elección es la mejor posible **con los campos que hoy existen**, y deja dos huecos medidos en la
review adversarial del 2026-09-07. Los dos producen el mismo síntoma: el importe del aviso es
correcto, pero la frase «lleva semanas sin moverse» es falsa.

**1 · Una liquidación retro-fechada no resetea el contador.** `SplitSettlement` no tiene
`createdAt` — `date` es su único campo temporal, y lo teclea el usuario. Si le pagué a Ana en
efectivo el 1 de agosto y lo registro el 15 de septiembre con esa fecha (pago parcial, queda
saldo), la actividad del par queda en «hace 45 días» y el nudge puede salir **minutos después de
registrar el pago**. Es justo el lado que el AC nombra primero: «Liquidar la deuda, aunque sea
parcialmente, resetea el contador».

**2 · Editar un gasto viejo cambia la deuda sin mover el reloj.** `SplitExpense` no tiene
`updatedAt`, y la actividad se mide con `createdAt`. Si Ana corrige hoy un gasto de hace dos
meses de 100 a 500, el reloj sigue en −60 días: esta noche sale «lleva semanas sin moverse: le
debes 500 a Ana», sobre una deuda que cambió hoy. Cubre también
`GroupExpenseService.updateOpeningBalance`, que tampoco toca `createdAt`. Y desde la card t3fq (2026-10-28) también el ALTA de un saldo
inicial sobre una pareja que ya tenía uno: `setOpeningBalance` edita el que había y su `createdAt` viejo se queda, así
que un saldo rehecho hoy puede adelantar el aviso.

## Por qué no se arregló en el PR original

Los dos necesitan **un campo de fecha nuevo en el store de Grupos**, y eso es exactamente el
tipo de cambio que el ticket padre documenta como el más delicado del repo: entry en el
traductor de records, migración del store `YalaGroups` y deploy de schema. Fuera del alcance de
un feature medium, y sin ninguna urgencia — el daño es un aviso prematuro, nunca un importe
falso ni una notificación a quien no debe recibirla.

## Solución propuesta (a evaluar, no decidida)

- `SplitSettlement.recordedAt: Date` y `SplitExpense.updatedAt: Date`, ambos con default
  explícito (CloudKit no admite propiedades sin default) y lectura default-safe para tolerar
  records viejos.
- La actividad pasa a ser `max(campo del usuario, campo del sistema)` en los dos casos.
- Checklist de schema completo en el ticket padre, sección «Si en algún momento se opta por la
  opción 1 o 2».

Alternativa sin tocar schema, más débil pero de coste cero: registrar la fecha de primera
observación local de cada fila en el propio `UserDefaults` del tracker. Se descarta de entrada
si el device es nuevo (restore), porque entonces «primera observación» es la fecha del restore.

## Acceptance Criteria

- [x] Registrar hoy una liquidación con fecha de hace 45 días resetea el contador de esa deuda.
- [x] Editar hoy el importe de un gasto viejo resetea el contador de ese par.
- [x] Los records anteriores a la migración no producen ningún aviso prematuro ni pierden el suyo (sin fecha del sistema se mide como antes).
- [x] Tests pure-logic sobre `GroupSettlementReminderService.activities` para los dos casos.
- [x] El recordatorio dice la fecha del último movimiento («Última actividad: 2 de noviembre.»).

## Medido en 2.1 (triage 2026-10-08)
- `GroupSettlementReminderService.swift:335` usa `expense.createdAt` y `:342` `settlement.date`.
- `SplitSettlement` sigue sin fecha de sistema (`SplitSettlement.swift:16-32`), y `SplitExpense` sin `updatedAt`.
- **Obsoleto:** ya no es un cambio de schema CloudKit. Con Grupos en backend, los campos nuevos van al manifest de Grupos (`split_settlements` y `split_expenses` en `group_capability_manifest.json`), y eso choca con `groups-canal-sin-capability-set` (cada columna nueva exige bump de canon).
- Baja a `low`: el daño es un aviso prematuro, nunca un importe falso.

Triage 2026-10-08: abierto · medium → low · El reloj del recordatorio sigue usando SplitExpense.createdAt y SplitSettlement.date; ningún modelo ni el manifest de Grupos tiene updatedAt/recordedAt.

## Hecho (2026-12-09, notificaciones 2.4 parte 3)

- `SplitSettlement.recordedAt: Date?` (se sella al crear) y `SplitExpense.editedAt: Date?` (lo sella
  `GroupExpenseService.updateExpense`, por donde pasan también los dos saldos iniciales). `editedAt` y no
  `updatedAt`: `updated_at` ya es columna del sistema en el servidor.
- La actividad es `SettlementReminderLogic.activityDate(user:system:)`: la mayor de las dos; sin la del sistema, la de
  siempre. Una liquidación nacida en el pull SIN la columna queda en `nil` (no con la hora del pull).
- El aviso añade «Última actividad: <fecha>.» en una línea aparte, tabla propia `Avisos24Deuda.strings` (16 idiomas).
- Canal: manifest de Grupos v5 (`since: 5` en las dos columnas), migración `qa/cloud/g43_01_group_activity_dates.sql`
  con su rollback y su script remoto. **Sin aplicar en ningún entorno.**
- Tests: `YalaTests/Avisos24Deuda/`.
- **Confirmar un pago no mueve el reloj, a propósito.** `recordedAt` se sella al REGISTRAR la liquidación, no al
  confirmarla (`GroupExpenseService.confirmSettlement`). Es coherente con lo que ya se decidió: la liquidación sin
  confirmar cuenta como actividad desde que se apunta, así que confirmarla días después no es un movimiento nuevo.
  Si algún día se quiere que confirmar cuente, la pieza es `confirmSettlement` (señalado por el revisor del gate).

## Para Dan — despliegue (BLOQUEANTE para que el reloj nuevo viaje entre teléfonos)

La app funciona sin nada de esto: contra un Worker v4 no manda ni pide las columnas, y el reloj cae a lo de antes en
lo que baja de otros teléfonos. El orden importa:

1. **Migración g43_01** en staging: `bash qa/cloud/g43_01-remote.sh staging apply` (antes, `state`). En producción,
   **solo después de g37_01** (la v4, hoy solo en staging): el Worker v5 también lleva `is_person`, y el guard del
   predeploy (`check-groups-columns-applied.mjs`) no deja desplegar sin las columnas.
2. **Worker** con `group_capability_manifest.json` v5 (staging, luego producción).
3. **La app** (la build que lleve este cambio). Puede salir antes que 1-2: declara la versión que el Worker anuncia.

Marcha atrás: Worker anterior primero (`wrangler rollback`), luego `bash qa/cloud/g43_01-remote.sh <env> rollback`.

## QA en device (pendiente, no bloquea)

Con Dan desplegado en staging, en Yala Dev: apuntar en un grupo de prueba un pago con fecha de hace 45 días y
comprobar que esa noche no sale el recordatorio de esa deuda; con otra deuda vieja, ver que el aviso trae la línea
«Última actividad: …».
