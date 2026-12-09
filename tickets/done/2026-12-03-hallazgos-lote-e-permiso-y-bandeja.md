---
id: 2026-12-03-hallazgos-lote-e-permiso-y-bandeja
status: done
priority: medium
area: planning
created: 2026-12-03
updated: 2026-12-03
source: hallazgos de cierres aprobados por Jürgen el 3-dic para 2.3.1 (card tablero-hallazgos-2-3-1-lote-e-version-del-permi-hcfv; el punto que queda fuera: card tablero-compartido-tu-registro-sigue-la-categori-zulr)
---

# Lote E de hallazgos de 2.3.1: permiso de IA del atajo y pendientes al asociar un pago planificado

## Qué cambia para quien usa Yala

- **El atajo de gasto rápido (Siri y Atajos) pide el permiso de IA vigente.** Quien aceptó una versión anterior del
  permiso de «Procesamiento de voz e imágenes» ya no manda el texto dictado a la IA: queda la lectura del importe en el
  teléfono, como sin permiso, hasta que acepte el texto actual. Es lo mismo que ya hacían la voz, la foto y la Bandeja.
- **Marcar un pago planificado como pagado con un registro ya hecho retira solo el pendiente de esa fecha.** Antes, desde
  la vista del pago (y desde la Bandeja con «Asociar un pago ya hecho»), desaparecían de la Bandeja todos los pendientes
  de ese pago, también los de otras fechas.
- **Saltar una fecha de un pago planificado retira solo su pendiente.** Antes se llevaba los de las demás fechas, y
  «Deshacer» solo devolvía el de la fecha saltada.

## Hallazgos y resultado

| Hallazgo | Resultado |
|---|---|
| h-ca013f02e9 · el atajo mira «aceptado» pero no la versión del permiso | Arreglado (`QuickExpenseIntent` usa `AIConsentRevision.hasCurrentProcessingConsent()`) |
| h-da70d9ea5f · asociar descarta todos los pendientes del pago | Arreglado, y la misma causa en «Saltar» |
| h-73dcbb8c98 · tu registro conserva la categoría vieja al editar un gasto compartido | Fuera, con card de decisión: hoy no se guarda si la categoría de tu registro la elegiste tú o vino del grupo, y no hay decisión escrita que diga cuál manda |

## Cómo se arregló

- `QuickExpenseIntent.swift`: el permiso se lee con el ayudante de la versión, el mismo de la Bandeja y de Apple Pay.
- `ScheduledDraftOccurrenceLogic.retiresOnResolving`: al resolver la ocurrencia X se retira el pendiente fechado ese día
  (desde la Bandeja la hoja se abre con la fecha del propio pendiente, también si la persona la editó) y el que retiene X
  (`heldOccurrence`, con el calendario de antes de avanzar la próxima fecha). Un adelanto fechado en una ocurrencia ya
  pagada o saltada cuenta como de la próxima fecha. La fecha que llega no se reinterpreta: con un pago de lunes y
  jueves, leer el jueves como la próxima fecha se llevaba el pendiente del lunes. Esos bordes los encontró el revisor
  con checklist en las rondas 1 y 2.
- `ScheduledPaymentsViewModel`: `associateTransaction(_:to:occurrence:)` y `skipOccurrence` retiran por esa regla.
  `ScheduledPaymentPaidSheet` pasa su ocurrencia (es la hoja de los dos caminos: vista del pago y Bandeja).

## Pruebas

`YalaTests/HallazgosLoteE/`: el atajo con el permiso apagado, con versión vieja (sin versión y una anterior) y con la
vigente, más el cableado del intent; la regla pura (asociar la próxima fecha, la atrasada, una futura, una fecha editada
antes y después de la próxima y en una ocurrencia posterior, un adelanto en un día ya pagado o saltado, un pago semanal
y uno de lunes y jueves) y el ViewModel con dos pendientes de fechas distintas (asociar cada una y saltar una). Cuatro
mutantes, uno por arreglo, caen.

## Fuera, y por qué

- **Categoría al editar un gasto compartido**: la regla pedida necesita saber de dónde salió la categoría de tu registro.
  Opciones en la card: marcarlo en el registro (campo sincronizado nuevo) o seguir solo el cambio que haces tú en
  «Editar», como la cuenta (card 8933).
- **`associateTransaction` avanza la próxima fecha aunque la ocurrencia asociada sea una atrasada**: no es de este
  hallazgo y no se toca.
- **«Otra transacción enlazada ese día» no cuenta como ocurrencia cubierta** al decidir si un adelanto es de la próxima
  fecha (sí cuentan pagada y saltada): la comprobación vive privada en `ScheduledPaymentDraftService`.
- **`heldOccurrence` no conoce los días elegidos de un pago semanal de varios días** (`selectedWeekdays`): un pendiente
  atrasado de un jueves en un pago de lunes y jueves se lee como de la próxima fecha. Es anterior a este cambio y lo
  comparten el barrido y el descarte del servicio.
