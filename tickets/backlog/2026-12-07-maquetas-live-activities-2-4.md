---
id: 2026-12-07-maquetas-live-activities-2-4
status: backlog
priority: medium
area: notifications
created: 2026-12-07
updated: 2026-12-07
source: Pedido de Jürgen (7-dic-2026, sesión 2 de 8 de maquetas 2.4). Diseño en docs/propuestas/live-activities-2-4/. Lotes L11 y L15 del roadmap 2.4. Card tablero-live-activities-2-4-construir-las-cuatro-r66k
---
# Live Activities de Yala: Apple Pay, pago planificado, presupuesto y voz (2.4)

**Espera la elección de Jürgen.** Las maquetas están en el artifact
https://claude.ai/artifact/MPZPs5FkSaQGS91aRSM8Qn (fuente: `docs/propuestas/live-activities-2-4/index.html`). La
elección se guarda en su base, colección `decisiones` (`propuesta`, `duracion`, `final`, `elegir`,
`botones-applepay`, `botones-pago`, `botones-presupuesto`, `botones-voz`, `voz-fondo`; cada documento con `opcion` y
`nota`). Este ticket describe la **recomendación A1**. Si Jürgen elige otra cosa, se reescriben las secciones afectadas
antes de encolarlo.

Se construye en dos lotes, como en el roadmap: **L11** (base + Apple Pay) y **L15** (pago planificado, presupuesto y
voz), que depende de L11.

## Paso 0 de L11: medir antes de construir

Hay que comprobar en el iPhone 14, con Yala cerrada, si `ApplePayTransactionIntent` puede abrir una Live Activity desde
la automatización de Wallet (adoptando `LiveActivityIntent`). El simulador no corre automatizaciones de Wallet.
**Si no abre, Apple Pay se queda con la notificación de hoy y L11 se corta ahí**; L15 sigue con su propia base.
En la misma prueba: si «Guardar» escribe con el iPhone bloqueado (protección de datos del almacén) y si iOS pide Face ID.

## Qué cambia para la persona (A1)

- **Apple Pay.** Tras pagar, la pantalla de bloqueo muestra «Registramos tu gasto»: monto grande, comercio y tarjeta, y
  en etiquetas la cuenta y la categoría que Yala sugiere. Botones «Editar» (abre la Bandeja con el gasto) y «Guardar»
  (lo guarda con lo sugerido, sin abrir Yala). Si falta la cuenta, un solo botón «Completar». Si no se leyó el monto,
  «Completar en Yala». Tras guardar: «Guardado ✓» con «Deshacer», que lo devuelve a la Bandeja.
- **Pago planificado.** El día del pago: nombre, monto, «Vence hoy» y la cuenta. Botones «Posponer» («Te aviso mañana
  a las 9:00») y «Marcar pagado» («Pagado ✓» con «Deshacer»). Sin cuenta asignada: «Elegir cuenta», que abre el pago.
- **Presupuesto.** Al cruzar un umbral: nombre, porcentaje grande, «S/ X de S/ Y» y una barra que se llena al
  aparecer, con los colores de Presupuestos (verde, naranja desde el 90 %, rosa al pasarse). Sin botones: el toque abre
  el presupuesto.
- **Voz.** Mientras dicta: «Escuchando…», el tiempo que corre y las últimas palabras, con «Cancelar» y «Listo». Al
  salir de Yala con la nota a medias, la grabación **se pausa** y la isla dice «En pausa» con «Seguir». Al terminar:
  «En tu Bandeja» con el gasto entendido. Sin Pro no hay Live Activity (la voz abre su hoja de Pro, como hoy).
- **Duración.** Cada tarjeta vive **5 minutos**. Si nadie la toca, se va y aparece la notificación de siempre (la de
  hoy, con su limpieza automática). Si se usó, su resultado se va solo a los 2 minutos y la notificación de respaldo no
  sale.
- **Isla.** Compacta: ícono de Yala y el monto (o el porcentaje en su color, o el reloj de la voz); «✓» tras la
  acción. Expandida: la misma tarjeta, con sus botones.

## Qué se toca

- `Yala/Resources/Info.plist`: `NSSupportsLiveActivities`. Para la voz con pausa no hace falta audio en segundo plano.
- Atributos compartidos (`ActivityAttributes` por caso) en un fichero que compilen la app y `YalaWidgets`.
- `YalaWidgets/`: una `ActivityConfiguration` por caso (pantalla de bloqueo, isla compacta, mínima y expandida) y su
  alta en `YalaWidgetsBundle.swift`.
- App Intents de los botones (`LiveActivityIntent`): Guardar y Deshacer (Apple Pay), Marcar pagado, Posponer y
  Deshacer (pago), Listo y Cancelar (voz). Cada uno acaba en ~1 s.
- `Yala/App/Intents/QuickExpenseIntent.swift` (`ApplePayTransactionIntent`): abre la tarjeta tras encolar el pago.
  `Yala/App/Services/ApplePayDraftService.swift`: convertir un pago de la cola en registro desde el intent «Guardar»,
  con la cuenta de `accountFromCard`/`matchedAccount` y la categoría de `matchedSubcategory`.
- `Yala/Services/ScheduledPaymentNotificationService.swift`: programar la tarjeta del día (Live Activity programada
  de iOS 26, por confirmar) y, si no existe, abrirla al primer arranque del día.
- `Yala/Services/BudgetAlertService.swift`: abrir la tarjeta donde hoy se manda el aviso (`checkBudgetsAndNotify`).
- `Yala/App/Views/Voice/VoiceRecordingView.swift`: abrir, actualizar, pausar y cerrar la tarjeta.
- Respaldo: la notificación de hoy se programa a los 5 min y se cancela si la tarjeta se usó
  (`NotificacionesQueSeLimpian`).
- Textos nuevos en los 16 idiomas.

## Criterios de aceptación

1. Con las Live Activities apagadas en Ajustes de iOS, cada caso se comporta exactamente como hoy.
2. Apple Pay con Yala cerrada: la tarjeta aparece; «Guardar» crea el registro con la cuenta y la categoría sugeridas y
   la Bandeja no lo muestra como pendiente; «Deshacer» lo devuelve a la Bandeja; sin cuenta sugerida no hay «Guardar».
3. Pago planificado: «Marcar pagado» deja el pago como pagado igual que el botón del detalle; «Posponer» lo vuelve a
   avisar al día siguiente.
4. Presupuesto: sale con el umbral más alto cruzado, una sola vez por umbral, con el mismo cálculo que el aviso de hoy.
5. Voz: «Listo» y «Cancelar» de la isla hacen lo mismo que los de la hoja; al salir de Yala la grabación queda en
   pausa y «Seguir» la retoma.
6. A los 5 min sin tocarla, la tarjeta se va y llega la notificación de siempre; si se usó, no llega.
7. Claro y oscuro; Dynamic Type hasta AX5 en la pantalla de bloqueo; VoiceOver lee monto, estado y botones.

## Pruebas previstas

- Unit: lógica pura del contenido de cada tarjeta (tabla de estados: con datos, falta cuenta, sin monto, sin cuenta
  asignada, 50/90/100 %, voz en pausa) y de la decisión «¿mando la notificación de respaldo?».
- Unit: intents de Guardar, Deshacer, Marcar pagado y Posponer contra un contenedor en memoria.
- XCUITest: lo que se ve dentro de la app (voz en pausa al volver, Bandeja tras «Deshacer»), con semillas `-uitest-*`.
- Device-QA en el iPhone 14 (Yala Dev): el Paso 0 de arriba, un pago real por la automatización con el teléfono
  bloqueado, el pago planificado del día y la caída a la notificación a los 5 min.

## Fuera

- Elegir cuenta o categoría con botones en la tarjeta (propuesta B): queda en las maquetas por si Jürgen la elige.
- Grabar con Yala en segundo plano (variante «sigue grabando»): pide la revisión de Apple; no entra en A1.
- Avisos de presupuesto o pagos desde el servidor (push): no se toma sin Jürgen.
