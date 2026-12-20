---
id: liveactivity-cerrar-tarjeta-gemela
status: done
area: "live-activities"
created: 2026-12-20
updated: 2026-12-20
card: YAL-632
source: "encargo 2026-12-20-liveactivity-cerrar-tarjeta-gemela (pieza P3 de la auditoría de Live Activities, YAL-625; Jürgen, t2488u)"
---

# Live Activities gemelas: usar una cierra también la otra

Sale del hallazgo H7 de la auditoría de Live Activities y notificaciones (`tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`). Cuando Apple Pay y el correo del banco del mismo pago abren dos tarjetas, tocar una («Aprobar en Yala», «Editar», «Completar» o la tarjeta) cerraba solo esa: la otra seguía en pantalla y su notificación salía a los 5 minutos.

## Qué cambia para quien usa Yala

Con las dos tarjetas del mismo gasto en la pantalla bloqueada, tocar una o pulsar «Guardar» en una cierra las dos. No llega la notificación de ninguna: la de Apple Pay se cancela en el teléfono y, si la gemela es la del correo, Yala le avisa al servidor de que ya se usó. Dos gastos distintos, aunque se parezcan, no se tocan.

## Qué se hizo

- `Yala/App/Logic/LiveActivities24/LiveActivities24Puente.swift`:
  - `LiveActivities24TarjetaGemela` decide la gemela. Primero mira el borrador compartido: el de Apple Pay por `VinculosDeAvisos`, el del correo por su identidad en la nube o su instante de creación (`AvisoBancoPush.Localizador`), y la unión de la Bandeja (`InboxJoinRecord`, que guarda el instante de lo absorbido). Con los dos borradores encontrados la respuesta es definitiva. Si falta alguno, la regla fuerte con lo que enseñan las tarjetas: mismo importe (±0,01), misma moneda dicha en las dos (la del correo se lee de la cifra que pinta el servidor) y comercio parecido (`InboxMatchLogic.merchantsLookAlike`, con los dos comercios presentes).
  - Uno a uno o nada: si una tarjeta casa con dos de la otra fuente, o la candidata casa con otra, no se cierra ninguna. Las que ya enseñan su resultado no cuentan.
  - `alTocar` busca la gemela y la cierra como si la hubieran tocado. «Guardar» (Apple Pay y correo) busca la gemela ANTES de guardar, porque guardar resuelve el borrador y con él el vínculo, y la cierra después.
- `LiveActivities24Gestor.swift` no se tocó.
- `YalaTests/LiveActivityTarjetaGemela/TarjetaGemelaTests.swift`: gemelas por datos y por borrador → cada una encuentra a la otra; otro importe, otra moneda u otro comercio → nada; dos pagos iguales con un correo → nada; el borrador que dice «otro gasto» gana a los datos; la cifra del servidor; el vínculo por borrador.

## Qué quedó fuera

- Unir las tarjetas al abrirse o cambiar su botón: depende de las decisiones 1 y 2 de la auditoría.
- Si la gemela es la del correo, el servidor se entera con el resultado «editado» (`LiveActivities24Correo.alTocar`), también cuando se pulsó «Guardar» en la de Apple Pay. `LiveActivities24Correo.swift` estaba fuera del encargo.
- El comercio que manda Apple Pay («El Pv Miraflores M095 3») a veces no se parece al del banco. Sin borrador compartido, esas dos tarjetas no se reconocen como gemelas: se prefirió eso a cerrar la de otro gasto.

## Cómo probarlo en el iPhone

1. Con Yala Dev y el correo del banco conectado, paga con Apple Pay algo que también avise por correo.
2. Espera a que estén las dos tarjetas en la pantalla bloqueada.
3. Toca una: Yala se abre y, al volver a la pantalla bloqueada, no queda ninguna.
4. Espera 5 minutos: no llega ninguna notificación de ese gasto.
