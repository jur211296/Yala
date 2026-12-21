---
id: liveactivity-canales-ios18-medir-y-preparar
status: done
area: "live-activities, gateway"
created: 2026-12-21
updated: 2026-12-21
card: YAL-645
source: "encargo 2026-12-21-liveactivity-canales-ios18-medir-y-preparar (decisión 6C de Jürgen, segunda parte, t2493u; auditoría YAL-625)"
---

# Canales de difusión de iOS 18 para la tarjeta del correo: medido y preparado

Esta pieza solo mide y prepara. No cambió código de la app, de la extensión ni del Gateway, y no desplegó nada.

La propuesta completa está en `docs/propuestas/live-activity-canales-ios18/propuesta.md`.

## Qué se midió

- **Límite de Apple:** 10.000 canales por app y por entorno (desarrollo y producción, cada uno con los suyos). Con un
  canal por tarjeta, que se borra al cerrarla, lo que cuenta son las tarjetas abiertas a la vez. En producción hubo
  12 en 24 h.
- **Un canal no abre tarjetas.** El push-to-start sigue yendo al token de inicio de cada teléfono, con
  `input-push-channel` en lugar de `input-push-token` (iOS 18 o posterior; Yala exige iOS 26).
- **Por canal se actualiza y se cierra**, y un solo envío llega a todos los teléfonos de la cuenta.
- **La app no necesita cambios**: esta tarjeta la abre iOS con el push, y la app no elige el tipo de push.
- **La cuenta de Apple:** hay que activar «Broadcast Capability» en cada App ID, a mano en el portal. Sirve la misma
  llave `.p8` del Gateway.
- **Sin medir todavía:** si Cloudflare Workers negocia HTTP/2 en los puertos 2195 y 2196, qué host de envío es el
  bueno (la página de Apple se contradice) y el cupo de envío, que Apple no publica.
- **En contra:** Apple recomienda tokens cuando el contenido es de una sola persona. Es una recomendación, no una
  prohibición.

## Qué sigue

Seis piezas chicas, en la propuesta, empezando por la que hace Jürgen: activar la capacidad en el App ID de Yala Dev.
Antes, la propuesta recomienda una semana de medición en producción para saber si la primera parte de 6C (permiso de
cierre con solo la sesión, más el reintento) ya basta.

Las tres preguntas para Jürgen, con sus opciones y la recomendada, están al final de la propuesta.

## Pruebas

No hay código, así que no hay pruebas. No se usó el simulador ni el iPhone 14.
