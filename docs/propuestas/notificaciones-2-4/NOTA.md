# Maquetas: notificaciones de Yala desde cero, 2.4 (7-dic-2026)

Artifact para decidir (público): https://claude.ai/artifact/C8Ca4CspvxCHPKR8NLiciL
La elección se guarda en la base del artifact: colección `decisiones`, un documento por tema (`propuesta`, `avisos`,
`frecuencia`, `silencio`, `acciones`, `bandeja`), cada uno con `opcion`, `nota` y `cuando`. Solo escribe quien puede
editar el artifact.

- `index.html`: la página publicada. Tres propuestas (A todo por importancia, B solo lo que pide algo, C un resumen
  al día) con dos variantes cada una; selectores de silencio, acciones y Bandeja; estados con avisos, deuda atrasada,
  vacío, error y sin Pro; claro y oscuro.
- `img/actual-*.jpg`: capturas reales de Yala Dev en el simulador (rama 2.3.1, 7-dic).
- Ticket de implementación: `tickets/backlog/2026-12-07-maquetas-notificaciones-2-4.md`.

## Recomendación

**B1**: suenan solo los avisos que piden una acción; lo informativo vive en Bandeja › Avisos (sección fija arriba),
sin sonar; silencio de 22:00 a 7:00 por defecto; el pago automático se aprueba desde la notificación eligiendo cuenta y
subcategoría. En dos lotes: M (inventario, ajustes, silencio, avisos en la Bandeja, botones fijos) y L (vista ampliada).

## Lenguaje visual de los avisos de 2.4

Lo fija esta sesión para que Live Activities (sesión 2) y Presupuestos con IA (sesión 6) lo reutilicen. Sección
`#lenguaje` del artifact.

| Nivel | Cuándo | Color claro / oscuro | Fondo claro / oscuro | Nivel de iOS |
|---|---|---|---|---|
| Necesita tu acción | Algo espera de ti (revisar, aprobar, vence, solicitud) | `#5457E8` / `#8E91FF` | `#ECECFD` / `#24254A` | activo; «vence hoy», urgente |
| Te conviene saber | Algo cambió, no pide nada ahora | `#A86400` / `#FFB547` | `#FFF1DB` / `#3A2A10` | activo o solo Bandeja |
| Para tu registro | Informes, recordatorios para anotar | `#5E6272` / `#A3A7B7` | `#EDEEF2` / `#26282F` | pasivo (sin sonido) |

Confirmación en verde (`#1F8A4C` / `#4FD08A`), error en rojo (`#C8352A` / `#FF7A6E`), siempre con el siguiente paso.

- **Tarjeta**: ícono de nivel en cuadro de 30 pt (esquina 8) · título con quién o qué y el monto · una línea de
  contexto · punto índigo si no se leyó · hasta dos botones (principal relleno, secundario en tono suave).
  «Descartar» solo dentro de Yala.
- **Tono**: el título dice qué pasó o qué falta; montos con moneda y dos decimales; sin emoji en el título, uno como
  mucho al inicio del cuerpo; lo que pide algo termina en el verbo; una negativa nunca en la pantalla bloqueada;
  fechas concretas, no «hace semanas».
- **Lo que Yala controla en una notificación de iOS**: texto, miniatura, hilo, nivel de interrupción, hasta 4 botones
  y una vista ampliada propia. No controla el color, la letra, el ícono ni el orden del banner.

## Medido en `2.3.1` (7-dic)

- Sin `UNNotificationCategory` ni `UNNotificationAction` ni `interruptionLevel` en el código; sin extensión de
  contenido. Sí hay extensión de servicio (`YalaNotificacionSinDuplicar`), que solo cambia el texto del push del banco.
- Ajustes › Notificaciones (`NotificationsSettingsView`): sin interruptor general ni horas de silencio. De fábrica solo
  «Pagos planificados» está encendido (`NotificationItem.createDefaults`); presupuestos, Grupos y deudas, apagados.
- `willPresent` enseña todo con banner, sonido y contador, sin filtrar por tipo.
- El borrador que crea un pago planificado (`ScheduledPaymentDraftService.createDraft`) no manda notificación; el aviso
  «Hoy toca pagar» lleva a `scheduledPayments/<id>`, no a la Bandeja.
- Recordatorio de deuda: umbral 21 días y cada 7 (`SettlementReminderLogic`); el reloj usa `SplitExpense.createdAt` y
  `SplitSettlement.date` (ticket `groups-settlement-reminder-stale-clock`).

## Parte 1 construida (8-dic-2026) — Para Dan

La app ya decide qué suena, el silencio y la Bandeja › Avisos. Del servidor falta una línea, sin desplegar:

1. En `gateway/src/groups/routes.ts`, donde se arma el `aps` de un aviso de grupo CON texto (rama `t.silent == false`),
   sumar `...groupNoticeApsFields(alert)` (exportada de `gateway/src/groups/notice.ts`). Al push silencioso, nada.
2. Correr `npx vitest run test/groups.avisos24.test.ts` y la suite del gateway.
3. Desplegar el Worker.

Qué cambia al desplegar: la actividad del grupo que no te toca llega sin sonar (`interruption-level: passive`), y
`mutable-content: 1` hace pasar todo aviso de grupo por la extensión `YalaNotificacionSinDuplicar`, que lo calla en las
horas de silencio y con «Avisos de Yala» apagado. Mientras no se despliegue, los avisos de grupo suenan como hasta hoy
(la app no puede tocar un push que no pasa por la extensión).
