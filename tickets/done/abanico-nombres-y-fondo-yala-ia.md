---
id: abanico-nombres-y-fondo-yala-ia
status: done
priority: medium
area: "mascota-yala-ia"
created: 2026-12-22
updated: 2026-12-22
card: YAL-694
source: "comentario de Jürgen al revisar en QA el lote 2 de la build 7 de 2.4 (22-dic-2026)"
---

# Nombres en el abanico del «+» y Yala IA sin círculo blanco

> Las cápsulas oscuras y el nombre de Yala IA encima no llegaron a publicarse: los sustituye el diseño de
> `abanico-mas-diseno-aprobacion`. El círculo translúcido de Yala IA sigue.

## Qué cambia para quien la usa

1. **Al mantener pulsado el «+», cada círculo dice su nombre desde que se abre:** Manual, Voz, Imagen y Yala IA (Gasto,
   Voz, Imagen y Yala IA en Compartido). Tres van a la izquierda de su círculo y el de Yala IA encima. Al deslizar, el
   resto baja de tono y se sigue leyendo.
2. **Yala IA ya no lleva un círculo blanco sólido** en el abanico ni en «Nuevo registro»: es translúcido, con un tinte del
   color del tema.

## Decisiones

- **Etiquetas:** cápsula oscura con letra blanca al lado del círculo, como los menús de Phantom, Ladder y pillowtalk en
  Mobbin. Se leen sobre claro y oscuro.
- **Fondo:** se compararon tinte del acento, vidrio claro con borde y solo borde (`capturas/2026-12-22-abanico-nombres/`,
  `comparacion-fondos.jpg`). Se quedó el tinte, que se lee como un círculo más, con un desenfoque para que no se vea lo de
  detrás.
- **Letra grande:** el nombre crece hasta AX1, como antes. Si no cabe hasta el borde, se encoge en vez de cortarse
  («Handmatig», en neerlandés, en un iPhone SE).
- `etiquetaAlDerecho` y su prueba de Refinamientos 2.4 se retiran: el nombre ya no cambia de lado, y su sitio lo miden
  `AbanicoNombresTests`.
