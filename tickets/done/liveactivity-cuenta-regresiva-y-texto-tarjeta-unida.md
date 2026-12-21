---
id: liveactivity-cuenta-regresiva-y-texto-tarjeta-unida
status: done
area: "live-activities"
created: 2026-12-21
updated: 2026-12-21
card: YAL-650
source: "encargo 2026-12-21-liveactivity-cuenta-regresiva-y-texto-tarjeta-unida (pieza de textos de la auditoría de Live Activities, YAL-625; Jürgen, t2493u)"
---

# Tarjetas de gasto: cuenta regresiva «Se va en…» y texto de la tarjeta unida

Sale de la auditoría de Live Activities y notificaciones (`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`),
decisiones 1B (la tarjeta unida lleva solo «Aprobar en Yala») y 2A (los 5 minutos cuentan desde el primer aviso).

## Qué cambia para quien usa Yala

- Las tarjetas de Apple Pay y del correo del banco dicen **«Se va en 4:58»** junto al monto mientras esperan, con un
  contador del sistema que corre solo. Con el resultado puesto («Guardado», «Volvió a la Bandeja») ya no sale.
- La tarjeta de Apple Pay que el correo completa, cuando llega con su marca, dice **«El banco lo confirmó»**, lleva la
  píldora **«Apple Pay + correo»** en la misma fila que la cuenta y la categoría, y un solo botón: «Aprobar en Yala».
- Cabe en los 160 pt que iOS deja, también con el texto más grande: la tarjeta mide lo mismo que antes (155 pt).

## Cómo funciona

- La hora de fin viaja en los **atributos** (`seVaEn`, segundos desde 1970), porque la vista de la tarjeta no recibe el
  `staleDate` (`ActivityViewContext` solo trae estado, atributos e `isStale`). En Apple Pay la pone el atributo al
  crearse, y la tarjeta que el gestor reabre al cambiar de estado la conserva. Lo fija `TarjetaVivaCuentaRegresiva`.
- La marca es `unida` en el estado. `TarjetaVivaUnida.presentar` pone el título, la píldora y deja solo el botón que abre
  Yala. Los textos los pone la extensión (tabla `LiveActivities24` de `YalaWidgets/Resources`, 16 idiomas): el servidor
  solo tiene que mandar `unida: true`, sin traducir nada.
- Sin `seVaEn` ni `unida` (todo lo que manda hoy el servidor) la tarjeta se ve como antes.

## Lo que queda

- **El servidor todavía no manda ninguno de los dos campos.** La tarjeta del correo no enseña la cuenta regresiva hasta
  que el push de inicio lleve `seVaEn` en sus atributos, y la unida no cambia hasta que `estadoApplePayCompletado` mande
  `unida: true`. Va en la card YAL-660 (https://linear.app/yala-pe/issue/YAL-660): este encargo prohibía tocar el servidor.
- Con la pantalla bloqueada y atenuada, iOS pinta los segundos como «4:--» y los vuelve a pintar al despertarla
  (medido en el simulador). Es del sistema.
- Si la tarjeta se pinta justo en su fin, el contador arranca en `min(ahora, fin)`: un intervalo al revés detenía la
  extensión (lo cazó el revisor con checklist).
- Los dos textos nuevos («Se va en», «Apple Pay + correo») salen en el idioma del sistema, no en el de la app: la
  extensión no conoce el idioma de la app y el servidor no traduce.

## Pruebas

- `YalaTests/LiveActivityCuentaRegresiva/CuentaRegresivaYTarjetaUnidaTests`: fin a los 5 minutos y paridad con el
  gestor, cuándo se esconde, lectura de lo que manda hoy el servidor, la tarjeta unida, los textos en los 16 idiomas y
  el cableado de la vista.
- Capturas de antes y después con los demos `applepay-unida` y `correo-cuenta-regresiva` (`-uitest-live-demo`).
