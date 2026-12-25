---
id: person-loan-reminder-needs-its-own-notice-type
status: done
priority: low
area: notifications
created: 2026-12-10
updated: 2026-12-25
card: tablero-el-recordatorio-de-un-prestamo-con-perso-8swo
source: "Encargo prestamos-personas-2-4 (10-dic-2026), criterio 6. Hijo de 2026-12-07-maquetas-prestamos-personas-2-4"
---

# El recordatorio de un préstamo usa el tipo de aviso «te pagaron» de Grupos

El aviso del día acordado (9:00, solo para quien prestó) sale con el nivel «Te conviene saber» de los avisos 2.4,
pero toma prestado `.grupoTePagaron` y abre Compartido (`GroupSettlementReminderService`, `deepLink: compartido`),
porque el catálogo de tipos (`TipoAviso24.swift`) estaba fuera del `toca:` del encargo.

## Hecho el 21-dic-2026 (YAL-127)

- Tipo propio, `prestamoPersona`, con su interruptor en Ajustes › Avisos: «Préstamos con personas». Nace encendido,
  sigue sin sonar y no depende de los avisos de Grupos. Apagarlo retira los programados y deja de apuntarlos en la
  Bandeja; encenderlo los vuelve a programar.
- El aviso abre la ficha de la persona. Antes no abría nada: nadie reconocía el enlace `compartido`. Los avisos ya
  programados o guardados con ese enlace abren Compartido, y los programados se renuevan al volver a la app.
- Su captura en la Bandeja: `-uitest-avisos24 prestamo` con `-uitest-seed-person-loans` siembra el recordatorio.

## Hecho el 25-dic-2026

- En Bandeja › Avisos, el recordatorio trae «Mandarle recordatorio» (la imagen para compartir) y «Mover fecha» mientras te
  lo deban. Si ya se saldó o se borró, no salen; si cambia con la tarjeta a la vista, se retiran al tocar.
- Mover la fecha a otro día retira el aviso de hoy y programa el nuevo.
- Captura: `-uitest-avisos24 prestamoAbierto` con `-uitest-seed-person-loans -uitest-seed-person-loans-flujo`.

Queda por ver en un iPhone el recordatorio que manda iOS de verdad.
