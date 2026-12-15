---
id: remote-wipe-signal-is-burned-even-when-the-session-ignores-it
status: done
priority: low
area: "sesiones, modo-nube"
created: 2026-09-14
updated: 2026-12-14
card: tablero-si-llega-vaciar-datos-desde-otro-disposi-mymh
source: "review adversarial de `remote-wipe-signal-honored-by-any-session`, lentes de caminos y de producto"
---

# La señal de vaciado se consume aunque la sesión la ignore, y no vuelve

## Lo medido (2026-09-14)

`PreferenceSyncService.checkForRemoteWipeSignal` marca la señal como procesada **antes** de preguntar si
esta sesión la obedece:

```swift
if remoteWipe > 0 && remoteWipe > localWipe {
    local.set(remoteWipe, forKey: WipeKey.localWipe)   // ← incondicional
    …
    guard decision.shouldProcess else { return }
```

Eso es deliberado y hace que el caso «no obedezco» sea idempotente. El efecto que no se atendió es que
**quema la señal para siempre**: `remoteWipe > localWipe` no vuelve a cumplirse nunca.

Dos consecuencias:

1. **La segunda evaluación no es una red en la dirección que parece.** El docblock de
   `RemoteWipeSignalDecider` dice que `ContentView.handleRemoteWipeSignal` re-evalúa con valores vivos.
   Cierto — pero solo puede CERRAR la puerta: si la detección no encoló el intent, no hay nada que
   drenar. Un eje transitoriamente equivocado en el punto de detección no se retrasa, se pierde.
2. **Cambiar de sesión después no la recupera.** Un dispositivo que ignora la señal y luego pasa a sesión
   privada («Activar Yala completo», devolver un móvil prestado, «Volver a iCloud») ya no se vaciará
   nunca por esa señal.

## Dónde muerde de verdad

En la ventana del cutover a `.cloud` y en la reversa: ahí la sesión es privada, las filas SON las del
Apple ID, y el dispositivo deja de obedecer durante minutos u horas (ver el ticket hermano
`storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal`). Con este comportamiento, esa ventana deja de
ser un retraso y se convierte en una pérdida permanente de la señal.

## Opciones

1. **Marcar solo cuando la decisión es definitiva** (fresh-install, o sesión que no obedece con el eje ya
   asentado) y dejar la señal viva cuando el eje pueda estar en tránsito. Pide distinguir «no obedezco» de
   «todavía no sé», que hoy el decisor no separa.
2. **Registrar la señal ignorada** en una key propia, para que un cambio posterior a sesión privada pueda
   consultarla. Reintroduce la pregunta de cuánto tiempo vive, y un vaciado que llega tarde asusta.
3. **Dejarlo**: asumir que quien no obedecía tampoco tenía datos del Apple ID que vaciar.

## Criterios de aceptación

- [ ] Decidido qué pasa con una señal que llegó durante una ventana transitoria del eje.
- [ ] El docblock de `RemoteWipeSignalDecider` dice lo que la segunda evaluación puede y no puede hacer.

## Medido en 2.1 (triage 2026-10-08)

- La marca incondicional sigue en `PreferenceSyncService.swift:514`, antes de `RemoteWipeSignalDecider.decide` (`:531`).
- El 2.º criterio ya está hecho: el docblock de `RemoteWipeSignalDecider.decide` (`RemoteWipeSignalDecider.swift:41-45`)
  dice que la segunda evaluación solo puede cerrar la puerta y cita este ticket.
- Falta el 1.º: decidir. `low` porque la ventana es la del cutover o la reversa y no se pierden datos: se quedan de más.

## Pregunta para Jürgen (triage 2026-10-08)

Qué hacer con una señal de vaciado que llega mientras el eje de sesión está en tránsito:

- **A** · Marcarla solo cuando la decisión es definitiva (opción 1 del ticket). Pide separar «no obedezco» de «todavía no sé».
- **B** · Guardar la señal ignorada para consultarla al pasar a sesión privada (opción 2).
- **C** · Dejarlo (opción 3) y cerrar la ventana por el otro lado: arreglar `storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal`,
  para que el eje no esté equivocado durante el cutover. Con eso, quemar la señal es correcto.

**Recomendación: C.** Ataca la causa, el eje equivocado, y no añade estado nuevo. Con C la prioridad es `low` y este ticket
se cierra cuando se cierre el hermano.

Triage 2026-10-08: abierto · medium → low · WipeKey.localWipe se sigue escribiendo antes de consultar el decisor; el docblock del decisor ya dice lo que la segunda evaluación no puede hacer (2.º criterio hecho), falta decidir qué hacer con la señal en la ventana del eje.

## Medido en el lote L22 (2026-12-08)

- La marca incondicional sigue: `PreferenceSyncService.swift:710` (`local.set(remoteWipe, forKey: WipeKey.localWipe)`) va
  antes de `decideNow()` (`:713`), que es donde se consulta `RemoteWipeSignalDecider.decide` (`:692`).
- El hermano `storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal` sigue en backlog, así que la opción C recomendada
  todavía no tiene dónde apoyarse.
- `PreferenceSyncService` no está en el alcance de este lote: no se tocó.

Sigue la pregunta del triage (A / B / C, recomendada C). Con C este ticket se cierra cuando se cierre el hermano.

## Decisión de Jürgen (2026-12-08, en el chat del lote L22)

**C**: se arregla primero `storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal` y este ticket se cierra con él.

## Resuelto (2026-12-14, card YAL-2, opción C de Jürgen)

Se cerró por el eje, como decidió Jürgen: el ticket hermano `storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal`
se resolvió en el mismo lote. El eje (`DestructiveScopeLogic.wipeSignalsAppleIDDevices`, que el receptor delega) lee ahora
el modo **o** el espejo montado, así que en la ventana del cambio de modo —la ida a la nube hasta el relanzamiento y la
vuelta a iCloud tras montar el espejo— la sesión privada obedece y la señal no se quema. Quemar una señal que la sesión no
obedece queda correcto: una sesión en la nube o solo-grupos no tenía datos del Apple ID que vaciar. No se añadió estado.
El docblock de `RemoteWipeSignalDecider.decide` dice ya por qué la segunda evaluación no necesita abrir la puerta.
Pruebas: `YalaTests/VaciarDatosSinRestos/EjeDelVaciadoAlCambiarDeModoTests.swift` (detección real en `.cloud` con el espejo
vivo: encola; con el eje solo por el modo, cero intents).
