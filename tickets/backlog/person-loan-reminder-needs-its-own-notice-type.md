---
id: person-loan-reminder-needs-its-own-notice-type
status: backlog
priority: low
area: notifications
created: 2026-12-10
updated: 2026-12-10
card: tablero-el-recordatorio-de-un-prestamo-con-perso-8swo
source: "Encargo prestamos-personas-2-4 (10-dic-2026), criterio 6. Hijo de 2026-12-07-maquetas-prestamos-personas-2-4"
---

# El recordatorio de un préstamo usa el tipo de aviso «te pagaron» de Grupos

El aviso del día acordado (9:00, solo para quien prestó) sale con el nivel «Te conviene saber» de los avisos 2.4,
pero toma prestado `.grupoTePagaron` y abre Compartido (`GroupSettlementReminderService`, `deepLink: compartido`),
porque el catálogo de tipos (`TipoAviso24.swift`) estaba fuera del `toca:` del encargo.

Falta:

- un tipo propio para que su interruptor en Ajustes › Avisos se llame como lo que es y no comparta el de «te pagaron»;
- abrir la ficha de la persona, no la lista de Compartido;
- en la Bandeja, «Mandarle recordatorio» y «Mover fecha» (maqueta), que hoy no están;
- su captura en la Bandeja: no hay gancho de prueba que adelante el reloj hasta las 9:00 del día acordado.
