---
id: 2026-12-08-aprobar-desde-el-aviso-2-4
status: done
priority: high
area: notifications
created: 2026-12-08
updated: 2026-12-09
card: tablero-aprobar-pago-automatizado-desde-la-notif-3ejh
source: encargo 2026-12-09-notificaciones-desde-cero-2-4-parte-2 (propuesta B1 elegida por Jürgen)
---
# Notificaciones 2.4, parte 2: aprobar el pago automático desde el aviso, eligiendo cuenta y categoría

Diseño: `docs/propuestas/notificaciones-2-4/` (B1). Parte 1: `tickets/done/2026-12-08-notificaciones-2-4-parte-1.md`.
Falta la parte 3 (reloj de la deuda atrasada).

## Qué cambia para quien usa Yala

- Al mantener pulsado el aviso «Netflix · S/ 44.90 listo para aprobar» se abre una vista con el monto, el comercio y el
  día, y dos filas de chips: las 3 cuentas y las 3 categorías que más usas, con lo sugerido ya elegido. Tocar otro chip
  lo cambia al instante. «Otra…» abre Yala en ese borrador, con lo que elegiste.
- Debajo, los botones del sistema: «Aprobar S/ 44.90» (con el teléfono bloqueado pide Face ID), «Recordar en 1 hora» y
  «Cambiar en Yala». Aprobar guarda el gasto con lo elegido, sin abrir Yala, y el aviso se retira.
- Un borrador sin cuenta o sin categoría, o de importe variable, no ofrece «Aprobar»: una línea dice qué falta y el
  botón es «Completar en Yala».
- Mismas reglas que deslizar en la Bandeja: con la cuenta archivada o un posible repetido no se guarda y llega el aviso
  «Netflix sigue en tu Bandeja» con el motivo.
- Si guardar falla, el borrador conserva lo elegido y llega «Netflix sigue en tu Bandeja»; su vista ampliada dice «No se
  pudo guardar» y ofrece «Abrir Yala para terminar».
- Un aviso de un pago que ya resolviste en Yala enseña «Ya está resuelto» y solo «Abrir Yala».
- Aprobar dos veces (dos toques, o la cola y el botón a la vez) no duplica el gasto.

## Cómo funciona

- Extensión nueva `YalaNotificacionAprobar` (vista ampliada, mismo App Group que `YalaNotificacionSinDuplicar`). No
  abre el almacén de SwiftData: pondría dos espejos de CloudKit sobre un mismo archivo y se saltaría `DraftService`.
- La app manda con el aviso una ficha (cuentas y categorías con sus textos ya traducidos al idioma de la app). La
  extensión deja lo elegido en una cola del App Group; la app la aplica al aprobar, al abrir el borrador y en cada
  vuelta a primer plano. Solo se aprueba un borrador pendiente, y la decisión sale de la cola antes de esperar nada.
- Lógica compartida: `Yala/App/Logic/Avisos24/Avisos24Aprobar.swift` y `Avisos24AprobarVista.swift` (compilan en la
  app y en la extensión). Lado de la app: `Avisos24AprobarApp.swift` y `Avisos24PagoAutomatico.aprobar`.
- La extensión usa una copia de los tokens del sistema de diseño (`YalaNotificacionAprobar/DSDeLaExtension.swift`),
  línea a línea igual que `DesignTokens.swift`: una prueba lo exige.
- Textos: `AvisosAprobar24.strings` en los 16 idiomas.

## Pruebas

- Unit: `YalaTests/Avisos24Aprobar/` (lógica, cola, tokens y fuente de la extensión, y el lado de la app con almacén en
  memoria: lo elegido se guarda, dos veces da un gasto, incompleto y archivada no guardan).
- XCUITest: `YalaUITests/Avisos24Aprobar/Avisos24AprobarUITests`, sobre la vitrina de DEBUG
  `-uitest-avisos24-aprobar-vista <listo|incompleto|noGuardado|resuelto|largo>` (XCUITest no puede mantener pulsada una
  notificación).
- iPhone 14 (no bloquea el merge): la vista ampliada de verdad, Face ID con el teléfono bloqueado, y que el gasto se
  guarda sin abrir Yala. Guion en el PR.

## Para Jürgen o Dan

- La extensión necesita sus App ID en el portal de Apple, con el App Group: `com.jurgenschmidt.yala.NotificacionAprobar`
  (grupo `group.com.jurgenschmidt.yala`) y `com.jurgenschmidt.yala.dev.NotificacionAprobar` (grupo
  `group.com.jurgenschmidt.yala.dev`). La firma automática los crea al archivar si la cuenta lo permite; si no, hay que
  crearlos a mano antes de subir a TestFlight.
