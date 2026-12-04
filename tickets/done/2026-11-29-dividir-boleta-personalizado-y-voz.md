---
id: 2026-11-29-dividir-boleta-personalizado-y-voz
status: done
priority: high
area: groups
created: 2026-11-29
updated: 2026-11-29
---
# «Dividir una boleta» más clara: «Personalizado», voz de marca, dictar el reparto, propinas editables y en %, scroll fluido

Pedido de Jürgen del 29-nov-2026 (13:58 Lima) tras probar «Dividir una boleta» en su iPhone con una boleta de
cevichería. Las decisiones del Paso 0 están en el encargo y en el PR.

## Qué cambia para quien usa la app

1. Bajo «¿Entre quiénes?», un texto amable: tú ya estás y se suma a todos, tengan Yala o no.
2. «Por líneas» pasa a «Personalizado» en la entrada y en la revisión.
3. «¿Quién comió qué?» pasa a «Escribe cómo lo dividimos y lo hacemos por ti», sin hablar solo de comida, con «O dinos
   cómo lo dividimos» debajo, que abre el micrófono. Lo dictado se transcribe y se suma al texto; la IA lee la foto, el
   texto y los nombres juntos al tocar «Repartir». Los nombres se reconocen aunque vengan mal escritos o mal transcritos
   («Negro» por «Nero», «Pepe» por «José», «Anita» por «Ana»), sin juntar nombres distintos («Mario» y «María»). Un aviso
   claro dice que es opcional y que en la siguiente pantalla se divide gasto por gasto.
4. Una propina, servicio o impuesto que diga el texto o la voz entra en el total y en «A cada uno», y toda propina,
   servicio o impuesto (de la IA o añadido a mano) se puede editar (nombre, % o monto, reparto) y borrar.
5. En la revisión, quién paga cada gasto es lo principal y el monto queda en segundo plano. Nada en índigo en las dos
   pantallas: los acentos pasan a primary.
6. Propina o servicio nuevo: porcentaje del subtotal o monto fijo, con nombre editable; se pueden añadir varios y cada uno
   elige su reparto. Un % se recalcula si cambian los gastos.
7. La revisión hace menos trabajo al desplazarse (medido antes y después).

## Diferidos

- Juntar el dictado y la lectura de la foto en un solo recibo del cupo (`receipt.photo` que consuma la nota abierta por
  `receipt.transcribe`): `gateway/src/ai/tasks.ts`.
- Grupos no incluye todavía un extra que la frase menciona (sigue la regla del 5-nov).
