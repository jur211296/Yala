---
id: lote-conciliacion-bandeja-post-tf
status: done
priority: medium
area: "conciliador, cuotas, inbox, presupuestos, mascota"
created: 2026-12-23
updated: 2026-12-24
card: YAL-742
source: "encargo 2026-12-24-lote-conciliacion-bandeja-post-tf; hallazgos de los cierres del 23-dic que Jürgen aprobó"
---

# Conciliación y Bandeja después de TestFlight

## Qué cambia para quien usa la app

1. **El interés de varias compras en una sola fila se cuenta una vez.** Si una de esas compras ya estaba en cuotas en Yala, su
   parte sale de la fila del banco y la conciliación cuadra.
2. **La Bandeja conserva las cuotas.** Una compra completa mandada desde la conciliación abre con «12 cuotas», y al guardarla (en
   el editor, deslizando o en lote) entra en cuotas, con su primer pago y sus intereses.
3. **El «Sí, es el mismo» deshace el ajuste del mes anterior** si ese ajuste existía por ese gasto. La tarjeta lo avisa antes de
   contestar.
4. **Con varios cobros idénticos, lo confirmado no se vuelve a preguntar.**
5. **«Te quedan» lleva «≈» al crear un presupuesto** si lo gastado sale de una tasa provisional: Primeros pasos, «Nuevo
   presupuesto» y Yala IA.
6. **Una sola Gota para las esperas.** No cambia nada de lo que se ve.

## Lo que hay que saber

- **Las cuotas del borrador van en `InboxDraft.evidence`** (`CuotasDelBorrador`), sin columna nueva: el iPhone no necesita
  ningún despliegue. Una versión anterior de la app ve el borrador como antes y lo guarda sin cuotas.
- **Yala web y el conector de IA quitan esa línea al enseñar «Lo que llegó»** (`loQueLlego`): hay que desplegarlos antes de publicar
  la build. Aprobar esa compra desde la web la guarda sin cuotas, como antes: ticket
  `web-aprobar-una-compra-en-cuotas-de-la-bandeja-pierde-las-cuotas`.
- **Pasar por una cuenta que no es de crédito no pierde las cuotas**: esperan a que el borrador vuelva a una tarjeta.
- **Solo se deshace el ajuste que puso «Ajustar»** (`AjusteDelCierre`), hecho después de apuntar el gasto. Uno hecho a mano no se
  toca: no se sabe con qué saldo se comparó. Lo deshecho queda apuntado en el ajuste y no se repite.
- **Si Yala no apuntó el interés** de la compra que ya estaba en cuotas, ese cobro sigue saliendo como falta.
- **La Gota de espera es `GotaDeEspera`**; se retiraron `GotaDeVozYFoto` y `GotaTrabajando`. La luz de detrás, el crecer con la voz y
  el índigo de la bienvenida son parámetros.

## Medido

- El fallo de los cobros idénticos se reprodujo con 4 cobros y 3 registros (3 «No» cruzados): es el primer caso de
  `CobrosIdenticosTests`.
- Capturas de antes y después de 12 esperas, en claro y oscuro, con la Gota quieta: iguales al píxel, salvo la ruedita de conciliar
  y la línea de luz de la foto, que se mueven solas. `GotaDeEsperaCapturas` las repite.
- Capturas de lo que sí cambia: `capturas/2026-12-24-lote-conciliacion-bandeja-post-tf/`.

## Residuales aceptados

- La fila de la Bandeja no dice que la compra va en cuotas; se ve al abrirla.
