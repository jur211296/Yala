---
id: 2026-12-08-correos-recibos-de-comercios-2-4
status: done
priority: medium
area: "mail, gateway, integraciones"
created: 2026-12-08
updated: 2026-12-08
card: tablero-integraciones-2-4-parte-3-leer-recibos-d-eqnq
source: "Integraciones 2.4, ronda 2 — Jürgen eligió «Correos lee correos de cualquier remitente» (8-dic, ticket 2026-12-07-maquetas-integraciones-2-4, «Lo que pide al servidor», punto 1)"
---

# Correos lee recibos de comercios (Rappi, Uber…) además de avisos del banco

## Qué cambia para la persona

Si reenvía a su dirección de Yala el recibo de un pedido de Rappi o de un viaje de Uber, el gasto aparece en la Bandeja
para revisar, con el total cobrado, la moneda (soles o dólares) y el comercio («Rappi», «Uber»). Una promoción, un
resumen semanal, un «tu pedido está en camino» o un correo de seguridad no dejan nada. Los avisos del banco y de las
billeteras se leen igual que antes.

## Qué se tocó

- `gateway/src/mail/read.ts`: solo las instrucciones de lectura (`MAIL_READ_SYSTEM_PROMPT`). Esquema, modelo, tope de
  tokens y validación no cambian: un recibo cabe en los mismos campos.
  - Un recibo de algo ya cobrado es movimiento; un aviso sin cobro, un pedido cancelado, un precio estimado o una
    retención pendiente, no.
  - Importe: el total cobrado (envío, propina y tarifas incluidos, descuentos restados), nunca el subtotal.
  - Comercio: la app que cobra (Rappi, Uber), no el restaurante, para que case con el aviso de la tarjeta.
  - Banco: solo si el recibo nombra con qué se pagó; Visa o Mastercard no son banco.
- `gateway/test/mail.recibos-comercios.test.ts`: muestras escritas a mano (Rappi y Uber en soles y en dólares; promoción,
  aviso de entrega, resumen y seguridad). Recorren el camino real (MIME → texto → petición → validación → Bandeja) con el
  proveedor simulado. Un bloque opcional manda las mismas muestras al modelo de verdad con `MAIL_RECIBOS_EVAL_KEY`.

Verificado: suite del gateway entera en verde; con las instrucciones viejas caen 6 pruebas nuevas (mutante).

## Para Dan

**Qué se despliega:** el Worker del gateway (`gateway/`), primero en staging. No hay migración de D1 ni secreto nuevo.

**Antes de desplegar (opcional, cuesta céntimos):** medir las instrucciones con el modelo de verdad sobre las muestras
escritas a mano:

```bash
cd gateway && MAIL_RECIBOS_EVAL_KEY=<clave de OpenAI de staging> npm test -- test/mail.recibos-comercios.test.ts
```

Las 8 pruebas «con el modelo de verdad» deben pasar. Si una falla, el texto de la prueba dice qué leyó el modelo.

**Después de desplegar en staging:**

1. Con la cuenta `test@yala-app.pe` en Yala Dev, abre Ajustes › Integraciones › Correos y copia la dirección de reenvío.
2. Reenvía a esa dirección un recibo real de Rappi y otro de Uber (uno de cada uno basta).
3. Abre la Bandeja en Yala Dev: deben aparecer dos gastos, con el total del recibo, su moneda y «Rappi» / «Uber».
4. Reenvía una promoción de Rappi o de Uber: no debe aparecer nada.
5. **Duplicado:** paga un pedido de Rappi con una tarjeta cuyo aviso del banco también se reenvía, y reenvía los dos
   correos (el recibo de Rappi y el aviso de la tarjeta). Anota si la Bandeja enseña uno o dos gastos. Hoy el servidor
   no los junta (cada correo tiene su propia huella), así que lo esperado es **dos**; si salen dos, abre una card con
   lo que viste para decidir si se juntan en la app o en el servidor.
6. Si todo cuadra, despliega en producción.

**Cómo volver atrás:** revertir el commit de este PR en `gateway/src/mail/read.ts` y volver a desplegar el Worker. No
deja datos que limpiar: los borradores ya creados se revisan en la Bandeja como cualquier otro.

## Fuera de alcance (notas)

- **Chip «Leyendo 3 correos» con remitentes exactos:** necesitaría guardar quién mandó cada correo leído (hoy el
  servidor guarda solo la huella del correo y el borrador, nunca el remitente). No se eligió; el chip se aproxima en el
  iPhone con los gastos que llegaron.
- **El mismo gasto por recibo y por aviso de la tarjeta:** no se junta en el servidor; queda medirlo (paso 5).
- **Recibos muy largos:** el modelo ve los primeros 6000 caracteres del correo. Rappi y Uber ponen el total arriba (hay
  una prueba que lo fija con un recibo largo); un comercio que lo ponga al final de un correo enorme podría quedar sin
  monto y no llegaría a la Bandeja.
