---
id: 2026-12-30-web-tarjeta-de-tipo-de-cambio-con-estilo-ajeno
status: backlog
priority: low
area: "web, panel"
created: 2026-12-30
updated: 2026-12-30
source: Sesión de YAL-893 (salud financiera en la web).
toca:
  - webapp/src/client/app/divisas.css
  - webapp/src/client/app/ElegirMoneda.tsx
---
# Yala web: la tarjeta de tipo de cambio lleva el estilo de otra pieza

**Qué pasa.** En el Panel, la tarjeta de ganancia o pérdida por tipo de cambio sale con el fondo teñido de índigo y doble margen; las demás
son blancas (o del color de tarjeta del tema) y en el iPhone también.

**Por qué.** `.dv-cambio` está dos veces en `divisas.css`: la de la tarjeta y la del cuadro «de una moneda a otra» de «Elegir tu moneda»
(YAL-859, `ElegirMoneda.tsx`). La segunda pisa a la primera.

**Arreglo.** Darle otro nombre a la clase de `ElegirMoneda.tsx` y mirar las dos pantallas en claro y oscuro.
