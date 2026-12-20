---
id: liveactivity-applepay-dedup-guardar
status: done
area: "live-activities, bandeja"
created: 2026-12-20
updated: 2026-12-20
card: YAL-630
source: "auditoría de Live Activities y notificaciones (YAL-625), hallazgo H4, pieza P1"
---

# Live Activity de Apple Pay: «Guardar» comprueba repetidos antes de guardar

## Qué cambia para quien usa Yala

Con el mismo pago en pantalla dos veces (la tarjeta de Apple Pay y la del correo del banco, caso Granja Azul S/ 55.00),
«Guardar» en la tarjeta de Apple Pay ya no crea un segundo gasto. Si ya hay un registro que parece el mismo pago, no
guarda: el gasto se queda en la Bandeja y la tarjeta pasa a ofrecer «Aprobar en Yala». Sin repetido, guarda como antes.

## Qué se tocó

- `LiveActivities24ApplePay.aprobar` recibe una búsqueda de repetidos opcional (`repetido`). Corre después de poner la
  cuenta que enseñó la tarjeta y antes de guardar. Con repetido, o con la búsqueda que no se deja leer, no guarda.
- El «Guardar» de la tarjeta (`guardar`) y el pedido con Yala cerrada que se cumple al abrir (`alCrearBorradores`) pasan
  `buscarRepetido`, que es `InboxDuplicateCheck.possibleDuplicate`: el mismo criterio que la tarjeta del correo.
- La tarjeta del correo también usa `aprobar`, sin la búsqueda: queda exactamente igual.

## Pruebas

`YalaTests/LiveActivityApplePayDedup/LiveActivityApplePayDedupTests`: repetido no guarda, sin repetido guarda, búsqueda
que falla no guarda, la búsqueda mira la cuenta de la tarjeta, los mismos tres casos con Yala cerrada, el botón «Aprobar
en Yala» y el cableado de los dos «Guardar».

## Qué quedó fuera

- Con Yala cerrada, la tarjeta se marca «Guardado» al pulsar, antes de que la app compruebe nada. Si al abrir resulta
  repetido, el gasto queda en la Bandeja pero la tarjeta ya se había cerrado como guardada. Reabrirla es una decisión de
  experiencia que no tomó este encargo.
- La tarjeta del correo guarda cuando la búsqueda de repetidos falla (`LiveActivities24Correo.aprobar`); la de Apple Pay
  ya no. No se tocó (fuera de alcance).
