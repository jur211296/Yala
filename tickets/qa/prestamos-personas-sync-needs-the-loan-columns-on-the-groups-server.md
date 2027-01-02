---
id: prestamos-personas-sync-needs-the-loan-columns-on-the-groups-server
status: qa
priority: medium
area: groups
created: 2026-12-10
updated: 2026-12-30
card: tablero-prestamos-con-personas-que-el-prestamo-v-m6wy
source: "Encargo prestamos-personas-2-4 (10-dic-2026), criterio 9. Hijo de 2026-12-07-maquetas-prestamos-personas-2-4"
---

# Un préstamo viaja como pago normal hasta que el servidor de Grupos tenga sus columnas

## Qué pasa hoy

La app 2.4 ya anota préstamos con personas («Le presté / Me prestó»). La marca de préstamo y la fecha acordada
(`isLoan`, `loanDueDate`) viven solo en el teléfono: el servidor de Grupos no tiene esas columnas. En otro
dispositivo, o en el teléfono de Diego, el préstamo llega como un pago normal. El saldo cuadra igual; lo que se
pierde es el desglose, la barra y el aviso.

## Qué espera

Que Dan aplique `qa/cloud/prestamos_2_4_loan_columns.sql` con `qa/cloud/prestamos_2_4-remote.sh` (el rollback es
`qa/cloud/prestamos_2_4_rollback.sql`). `loanRemindMe` no viaja a propósito: el recordatorio es solo de quien prestó.

## Después del despliegue

- Declarar las columnas en el cliente (`GroupsSyncCapability.columnSince`, manifest, `GroupEntityEmissionMap`, apply).
- Criterio 9: el préstamo viaja a un segundo dispositivo, y Diego, si tiene Yala y aceptó la invitación, lo ve al
  revés («Me prestó»). Device-QA en el iPhone 14 con Yala Dev y la cuenta de staging.

## Hecho (2026-12-30, YAL-857)

Las columnas están en staging y producción desde el 11-dic, y la app ya las sube y las baja (manifest de Grupos v6). Los préstamos
apuntados antes vuelven a subir con su marca la primera vez que el teléfono habla con el gateway nuevo.

## Guion de QA (después de desplegar el gateway)

1. En el iPhone 14 con Yala Dev, abre a una persona en Compartido y toca «Le presté»: S/ 50, con fecha para devolver.
2. En otro iPhone con la misma cuenta, abre a esa persona: sale el préstamo con su fecha, no un pago suelto.
3. En el teléfono de la otra persona sale como «Me prestó».
4. Un préstamo que ya tenías de antes sigue como préstamo en los dos.
