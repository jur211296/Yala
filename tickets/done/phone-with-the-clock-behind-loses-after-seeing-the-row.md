---
id: phone-with-the-clock-behind-loses-after-seeing-the-row
status: done
priority: low
area: "modo-nube, sync, groups"
created: 2026-10-07
updated: 2026-12-09
card: tablero-con-la-hora-del-iphone-atrasada-tu-edici-6wpl
source: "residual de `personal-clock-ahead-wins-every-conflict-until-real-time-catches-up` y `groups-clock-ahead-wins-every-conflict-until-real-time-catches-up` (2026-10-07)"
---

# Un teléfono con la hora ATRASADA pierde sus cambios sobre filas que ya vio, y se queda divergente

## El problema, en lenguaje de usuario

Bruno tiene la hora de su iPhone una hora atrasada. Ve un gasto que editó Ana, lo cambia, y su cambio desaparece del
servidor sin aviso; en el iPhone de Bruno sigue viéndose su versión, y en los demás la de Ana. Dura hasta que alguien
vuelva a editar ese gasto.

## Por qué pasa (inferido del código, 2026-10-07)

Es la mitad que el tope del servidor no cubre. Los tres pulls integran el HLC de cada fila que bajan
(`HLCClock.observePulled`), pero con la guarda de 5 min de `receive`: con el reloj de Bruno una hora atrasado, la fila
de Ana va «una hora por delante» de su hora y no se integra. Su edición sale estampada con su hora, por DEBAJO de la de
Ana, el servidor la descarta (`all_units_stale` / `stale`), Bruno purga su fila del outbox y no vuelve a bajar nada,
porque el servidor no cambió.

Con el tope del servidor el teléfono ADELANTADO quedó acotado a un minuto; el atrasado no tiene tope posible desde el
servidor (su HLC está en el pasado).

## Qué habría que decidir

- ¿Integrar sin guarda lo que baja del servidor? Desde `hlc01` todo lo guardado es `≤ now() + 60 s` del servidor, así
  que integrarlo mueve el reloj de Bruno como mucho a la hora real + 1 min. El riesgo: un servidor SIN la migración
  (legacy) contagiaría un adelanto de meses.
- ¿O que el servidor «toque» la fila tras un `noop` por obsoleto, para que el perdedor la vuelva a bajar? Descartado en
  el Paso 0 de 2026-10-07 porque en Grupos cada re-bajada notifica «gasto modificado» a todos los miembros.

## Criterios de aceptación

- [x] Decisión escrita.
- [x] Test: con el reloj una hora atrasado, la edición de una fila ya vista no se pierde en silencio.

## Medido en 2.1 (triage 2026-10-08)

- `HLC.swift` `observePulled` sigue llamando a `receive(remote:now:)` con su guarda de deriva y devuelve `.rejected` sin integrar; lo usan `CloudSyncEngine.receiveRemoteClock`, `GroupsSyncClient` y `PrefsOutbox`.
- Recomendación sobre la decisión: integrar sin guarda solo lo que baja del servidor con el tope de `hlc01` puesto (acota el salto a la hora real + 1 min), y mantener la guarda contra un servidor legacy. La prioridad es la que tendría con esa opción.

Triage 2026-10-08: abierto · low → low · el hueco sigue, pero exige el reloj atrasado más de 5 min a mano; mismo peldaño que sus gemelos del reloj adelantado, en qa como low.

## Medido en el lote L23 (2026-12-08) — la opción recomendada no es segura tal cual

**Lo que se midió.** El reloj HLC es UNO por canal (`SyncCursor.clockLatestHLC`) y lo comparten dos emisores distintos:
`sendLocal` (drain, sin guarda) y `send` (subida del snapshot de la ida, huérfanas del adopt y remap de identidad), que
CONSERVA la guarda de 5 min de deriva. Integrar sin guarda lo que baja del servidor con el teléfono una hora atrasado dejaría
`latest` una hora por delante de su hora de pared, y entonces `send` lanzaría `ClockDriftError` en cada llamada hasta que la
hora real alcance… que en un teléfono atrasado de forma fija no llega nunca. Sus llamadores la tratan como pasajera
(`.transient`): la ida y el adopt de ese teléfono se quedarían esperando sin avanzar. Es justo la población del ticket.

**Opciones:**
- **A (recomendada).** Integrar sin guarda lo que baja **y** que `send` mida la deriva contra `max(hora de pared, último HLC
  visto del servidor)`: si la hora del servidor ya va por delante, la del teléfono no es la de referencia. Toca `HLC.swift` y
  los tres pulls; pide su banco (`ClockAheadServerCapTests` como molde).
- **B.** Integrar sin guarda solo en el canal de Grupos y en las preferencias (no usan `send`), y dejar el personal.
- **C.** Asumirlo: exige el reloj atrasado más de 5 min a mano.

## Cerrado (2026-12-09) — opción A

Decisión de Jürgen del 2026-12-09: opción A. Lote `2026-12-09-decisiones-nube-reloj-alta-cruce-2-4`.

- `HLCClock.observePulled` integra sin la guarda de deriva lo que baja de los tres pulls (personal, Grupos y
  preferencias). Es seguro porque el servidor acota todo HLC guardado a su hora + 60 s (`hlc01`, aplicada en staging y
  producción el 2026-10-07): integrarlo mueve el reloj del teléfono, como mucho, a la hora real + 1 min.
- El reloj guarda el mayor HLC visto del servidor (`serverReference`, en memoria) y `send` mide la deriva contra
  `max(hora de pared, esa referencia)`. Así el teléfono atrasado que ya vio la fila no lanza `ClockDriftError` en la
  subida del snapshot, el adopt ni el remap (el bloqueo que el lote L23 midió), y uno adelantado sigue acotado.
- `CloudSyncEngine.loadClock` conserva la referencia al recargar el reloj.
- Pruebas: `YalaTests/LoteDecisionesNube/RelojAtrasadoTests.swift` (reloj y motor con store en disco: la edición tras
  ver la fila sale por encima, `send` no lanza, y el control sin referencia) y los casos de `ClockAheadServerCapTests`
  que esperaban `.rejected` y ahora integran.
