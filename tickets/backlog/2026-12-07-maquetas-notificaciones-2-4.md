---
id: 2026-12-07-maquetas-notificaciones-2-4
status: backlog
priority: medium
area: notifications
created: 2026-12-07
updated: 2026-12-08
source: tablero tablero-lote-l14-notificaciones-desde-cero-7mi0 (lote L14 de 2.4; maquetas pedidas por Jürgen el 7-dic)
---
# Notificaciones 2.4: solo suena lo que pide algo, y se resuelve desde el aviso

Diseño en el artifact https://claude.ai/artifact/C8Ca4CspvxCHPKR8NLiciL (fuente: `docs/propuestas/notificaciones-2-4/`).
**Elegida B1 (8-dic-2026). Parte 1 construida**: `tickets/done/2026-12-08-notificaciones-2-4-parte-1.md`. Quedan la parte 2 (vista ampliada del aviso del pago automático) y la parte 3 (reloj de la deuda atrasada).

Antes: **Espera la elección de Jürgen**: este ticket describe la recomendación de la sesión (B1). Si elige otra variante, se
reescribe la sección «Qué se construye» antes de encolar. Pasa a `done/` cuando el diseño quede elegido y este ticket
reescrito con lo elegido; la construcción se encola como lotes aparte.

Cubre las cards: «Rediseñar las notificaciones desde cero», «Aprobar pago automatizado desde la notificación: cuenta y
subcategoría», «2.2 · Notificaciones dentro de la Bandeja» y «El recordatorio de deuda dice “lleva semanas sin
moverse”» (ticket `groups-settlement-reminder-stale-clock`).

## Qué cambia para quien usa Yala (B1)

- Suenan solo los avisos que esperan algo: gasto capturado por revisar, pago automático listo para aprobar, pago que
  vence hoy o vencido, pago de la tarjeta, alguien que pide entrar al grupo, gasto del grupo donde te toca pagar, deuda
  que espera, presupuesto al 100 %, la prueba de Pro y el error del atajo.
- Lo informativo (informes, presupuesto al 50-90 %, actividad del grupo que no te toca, «te pagaron», pagos en N días)
  no suena: aparece en **Bandeja › Avisos**, sección fija arriba, con punto de no leído.
- **Silencio de 22:00 a 7:00 por defecto**, editable. Lo de la noche llega a las 7:00 sin sonar.
- **Interruptor general** y una lista corta de interruptores en Perfil › Notificaciones.
- El pago automático avisa (hoy no lo hace) y **se aprueba desde la notificación** eligiendo entre las 3 cuentas y
  subcategorías más usadas; «Otra…» abre Yala.
- El recordatorio de deuda cuenta desde que se **registró** el último movimiento, no desde la fecha tecleada, y dice la
  fecha del último movimiento.
- Lenguaje visual: tres niveles (acción índigo, saber ámbar, registro gris) con el mapa a los niveles de iOS; tabla en
  `docs/propuestas/notificaciones-2-4/NOTA.md`.

## Qué se construye (dos lotes)

**Lote 1 (M)** — inventario, ajustes, silencio, Bandeja y botones fijos.
- Modelo de nivel por tipo de aviso y `interruptionLevel` (pasivo, activo, urgente para «vence hoy»).
- `NotificationsSettingsView`: interruptor general, lista B1, horas de silencio. Migración: quien ya tenía un informe o
  recordatorio encendido lo conserva.
- Servicio de notificaciones: filtro por tipo antes de `center.add`; aplazar al fin del silencio lo local.
- Push de Grupos (gateway): de noche, sin sonido (`interruption-level: passive`) o retenido; el horario del usuario
  tiene que viajar al servidor. **Despliegue del Worker: lo hace Dan.**
- Aviso nuevo del pago automático al crear su borrador (`ScheduledPaymentDraftService.createDraft`), con destino al
  borrador en la Bandeja e identificador `draft-<id>` (se limpia al resolver el borrador, como los demás de borrador).
- Bandeja: modelo de «aviso» persistido (tipo, nivel, texto, destino, leído), sección fija arriba con «Ver los N».
- Categorías con botones fijos («Aprobar» con lo sugerido y Face ID si está bloqueado, «Recordar en 1 hora»,
  «Cambiar en Yala») para capturas y pago automático; «Aprobar» solo si el borrador está completo.

**Lote 2 (L)** — aprobar eligiendo cuenta y subcategoría.
- Extensión de contenido de notificación (target nuevo) con chips y dos botones, interacción habilitada.
- Lee y escribe el borrador en el almacén compartido del App Group (comprobar que el store de la Bandeja vive ahí; si
  no, la extensión deja la decisión en una cola del App Group y la app la aplica al abrir).
- Error de guardado: «No se pudo guardar» + «Abrir Yala para terminar»; el borrador conserva lo elegido.

**Deuda atrasada** (va con el lote 1 o aparte): `recordedAt` en pagos y `updatedAt` en gastos de Grupos, en la app y en
el servidor de Grupos; la actividad es `max(fecha del usuario, fecha del sistema)`. Checklist de schema del ticket
`groups-settlement-reminder-stale-clock`. Toca sync y servidor: revisor con checklist del `/gate`.

## Criterios de aceptación

- [ ] Con los ajustes de fábrica, un día con los eventos del artifact hace sonar 8 avisos, no 14.
- [ ] Informes, presupuesto bajo el 100 % y actividad de grupo que no te toca aparecen en Bandeja › Avisos y no suenan.
- [ ] Entre 22:00 y 7:00 no suena nada; lo de la noche se entrega a las 7:00 en silencio.
- [ ] El interruptor general apaga todo y los ajustes muestran el aviso de iOS apagado con «Abrir Ajustes».
- [ ] Un pago planificado que crea su borrador manda «Netflix · S/ 44.90 listo para aprobar»; tocarlo abre ese borrador.
- [ ] «Aprobar» desde la notificación guarda el borrador con la cuenta y subcategoría elegidas, y el aviso se retira.
- [ ] Un borrador sin cuenta o sin subcategoría no ofrece «Aprobar» en la notificación.
- [ ] Registrar hoy un pago con fecha de hace 45 días reinicia el reloj de esa deuda; editar hoy un gasto viejo, también.
- [ ] Quien tenía «Resumen del día» encendido lo sigue recibiendo tras actualizar.

## Pruebas previstas

- Unit: clasificación tipo → nivel → suena/Bandeja; aplazamiento por silencio (bordes 21:59, 22:00, 6:59, 7:00, cambio
  de día); migración de ajustes; reloj de la deuda con `recordedAt`/`updatedAt`; «Aprobar» solo con borrador completo.
- XCUITest: ajustes (general, lista, silencio); Bandeja › Avisos con no leídos, vacío y deuda atrasada; toque del aviso
  del pago automático abre el borrador (`-uitest-notification-tap-link`).
- iPhone 14 (device-QA, no bloquea el merge): acciones con el teléfono bloqueado (Face ID), vista ampliada, push de
  Grupos de noche.
