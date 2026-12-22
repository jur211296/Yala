---
name: ver-cerrarse-una-tarjeta-en-vivo
description: Para probar en el simulador que Yala cierra una Live Activity, manda el registro de liveactivitiesd; la captura de la pantalla bloqueada engaña (pantalla atenuada, y iOS relanza Yala para atender la tarjeta)
metadata:
  type: reference
  titulo: Ver cerrarse una tarjeta en vivo
  indice: simulador-y-capturas
---

Medido el 2026-12-22 (YAL-689): cuatro capturas de la pantalla bloqueada no probaban nada y el registro lo dijo a la primera.

- Oráculo: `xcrun simctl spawn <udid> log show --last 2m --predicate 'process == "liveactivitiesd"'` y buscar
  «Created activity: <id>» y «Ending activity <id> for XPC participant content source process(<bundle>)»: dice quién la cerró y cuándo.
- `axe button lock` dos veces deja a menudo la pantalla atenuada, sin tarjetas. Una vez más la despierta.
- `simctl launch --console-pty` en segundo plano dentro de `sim-lock.sh` retiene el turno hasta que muere: no lo dejes vivo.
