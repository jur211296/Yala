---
id: cloud-group-reject-can-expel-a-member-approved-on-another-device
status: done
priority: low
area: "groups, modo-nube"
created: 2026-10-20
updated: 2026-11-29
source: "residual de cloud-group-reject-request-always-fails (2026-10-20)"
---

# «Rechazar» con el estado viejo podría expulsar a quien ya se aprobó desde otro aparato

## En lenguaje de usuario

Apruebo una solicitud en el iPad y, antes de que el iPhone se entere, la rechazo en el iPhone. La persona queda fuera del grupo en vez de dentro.

## Lo medido (2026-10-20)

- El rechazo de un grupo de la nube usa `remove_member`, que deja `rejected` a un pendiente y `removed` a un activo. El cliente exige la solicitud pendiente EN LOCAL antes de llamar, pero el servidor no sabe qué creía el cliente.
- En el canal backend hay un solo admin por grupo (no existe RPC de cambio de rol), así que solo pasa con el mismo admin en dos aparatos y en la ventana del pull.

## Lo que habría que decidir

Si vale un RPC `reject_member` que solo actúe sobre `pendingApproval` (migración aditiva + allowlist y aviso del gateway, en los dos entornos), o se deja.

## Cruce con el tablero (2026-10-25, lote 12.7, card oayf)

Absorbe a su duplicado `groups-reject-can-expel-a-member-approved-elsewhere` (descartado). Sigue sin `reject_member` en el
gateway y `GroupService.rejectMember` sigue usando `remove(...)`. **El riesgo creció**: desde `set_member_role` (g22_01) un
grupo puede tener varios administradores, así que «aprobado en otro dispositivo» ya no es solo el del mismo admin.

## Resuelto (2026-11-29, lote «Cuenta y gateway 2.3»)

Se eligió el RPC: `reject_member` (`qa/cloud/g23_reject_member.sql`, marcha atrás en `g23_reject_member_rollback.sql`) solo
rechaza a quien sigue `pendingApproval`; si no, devuelve su estado sin escribir (`changed: false`). En la allowlist del
gateway, con aviso a la persona solo con `changed: true`, y `GroupService.rejectMember` la usa. Desplegada en staging y
producción (Supabase y Worker). Pruebas: banco local con Postgres 17, `gateway/test/finde23-cuenta-y-gateway.test.ts`,
`YalaTests/Finde23CuentaYGateway/RejectMemberTwoAdminsTests` y un recorrido real en staging con dos admins. Detalle en
`tickets/done/2026-11-27-finde-cuenta-y-gateway.md`.
