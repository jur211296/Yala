---
id: 2026-11-27-aviso-banco-push
title: "Aviso del banco y Apple Pay: notificación al llegar y la IA propone categoría y cuenta (Pro)"
status: done
priority: high
area: correo-banco
version: "2.3"
created: 2026-11-27
---

# Aviso del banco y Apple Pay: notificación al llegar y la IA propone categoría y cuenta (Pro)

Decisiones de Jürgen del 27-nov-2026 (20:57 y 21:32 Lima): en 2.3, prioridad alta. Cards «Aviso del banco reenviado:
notificación push apenas llega» y «Pro: la IA propone categoría y cuenta en lo que llega por correo del banco y Apple Pay».

## Qué cambia para la persona

1. Al llegar un aviso del banco reenviado desde Gmail, le llega una notificación aunque Yala esté cerrada («Nuevo
   movimiento del banco · S/ 25.90 en Tambo»). Al tocarla se abre la Bandeja en ese borrador. Varios avisos seguidos se
   agrupan en la misma pila.
2. Al terminar el último paso de la guía de reenvío, Yala explica para qué quiere avisar y pide el permiso.
3. El borrador del correo elige la cuenta también cuando el banco tiene varias con su nombre: el aviso dice si fue
   tarjeta de crédito o débito, y eso separa «BCP Crédito» de «BCP Débito».
4. Si el historial del comercio no da la categoría o la cuenta no sale clara, la IA propone una de las de la persona:
   en el correo, para todos y sin límite desde el 29-nov-2026 (antes, con Pro o en el cupo de prueba); en Apple Pay,
   solo con Pro. Lo propuesto lleva «Sugerido por
   Yala IA» en la Bandeja.
5. Si la cuenta elegida no tenía guardados los 4 últimos dígitos del aviso, el borrador ofrece guardarlos.

## Diagnóstico del caso real (BCP · ****9523, S/ 69.00, MP*BENINO, 27-nov 21:28)

Medido el 28-nov con el conector de Yala sobre los datos de Jürgen: la lectura devolvió banco «BCP», PEN y `9523`. En la
escalera de cuenta (`CuentaSolaAlLeer`): ninguna cuenta tiene «Número de cuenta», así que los 4 dígitos no casan; el
nombre entero de ninguna cuenta está escrito en «BCP»; la palabra «bcp» casa con «BCP Crédito» y «BCP Débito» (las de
USD son líneas de sus tarjetas y no entran) → varias; la divisa no desempata (las dos en PEN) y la regla de la única
cuenta en la divisa tampoco (cinco en soles). El tipo «Tarjeta de Crédito» estaba en el correo y la lectura no lo
extraía.

## Decisiones

Las doce del Paso 0 del encargo (`encargos/lanzados/2026-11-28-aviso-banco-push.md`). Las que cambian el producto:
push visible con texto (no silencioso), token y listas en el KV del gateway (sin cambio de Supabase), la clase de
tarjeta como desempate determinista, y la marca «Sugerido» apuntada en el teléfono (otro aparato no la ve).

## Fuera

- Foto, voz y Siri no cambian. El copy de los pasos de Gmail (lote «Arreglos 2.3») tampoco: solo se añade el aviso del
  permiso al final.

## Resultado (28-nov-2026)

- **Gateway**: staging `6fb97f8d` (rollback: `6d1dff6e`) y producción `bcce08e0` (rollback: `c9127f59`, la versión
  de Dan del 25-nov desde 537c9b20b). Las dos desde 537c9b20b verificada byte a byte contra lo desplegado, más solo
  `src/mail`, `src/push/register`, `serverCanary` e `index`. Rollback: `npx wrangler rollback <versión> [--env production]`
  desde `gateway/`.
- **`/mail/context`** (nombres de subcategorías y cuentas, con su clase y divisa, en el KV, 90 días): aprobado por
  Jürgen el 28-nov (opción 1).
- **Probado en el iPhone 14 contra staging**: permiso al final del paso de Gmail; notificación con Yala cerrada ~2 s tras
  el correo; el toque abre ese borrador; tres avisos sin duplicados; el correo real de BCP crédito ****9523 elige
  «BCP Credito», ofrece ••9523 y lo guarda; canario `bankMailPushDelivered`. La lista subió al KV (2 cuentas); la
  cuenta de staging no tiene categorías, así que la propuesta de categoría por IA no se vio en el teléfono.

## Device-QA pendiente (Jürgen, cuando pueda)

1. Yala Dev en el iPhone 14 con una cuenta de staging **con categorías**. Para el correo no hace falta Pro: desde el
   29-nov-2026 todo lo del correo del banco es gratis y sin límite, también la categoría y la cuenta que propone la IA
   (decisión de Jürgen; lo implementó el PR «Correo del banco gratis»). Pro solo para el paso 3.
2. **Sin Pro**, reenvía un aviso de un comercio sin historial → la notificación llega; en la Bandeja el borrador trae
   categoría con «Sugerido por Yala IA».
3. Con Pro encendido (toggle de Dev), paga con Apple Pay un comercio nuevo (atajo de Apple Pay) → el borrador trae
   categoría y cuenta propuestas con la misma marca. Sin Pro, no trae propuesta: Apple Pay con IA sigue siendo Pro.
4. Producción: con TestFlight y tu cuenta real, reenvía un aviso → llega la notificación (aquí el APNs es el de
   producción, que en staging no se pudo probar).
