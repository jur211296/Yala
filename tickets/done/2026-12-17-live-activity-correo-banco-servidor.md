---
id: 2026-12-17-live-activity-correo-banco-servidor
status: done
priority: high
area: gateway
created: 2026-12-17
updated: 2026-12-17
source: encargo 2026-12-17-live-activity-correo-banco-servidor (pedido de Jürgen del 17-dic, YAL-560)
---
# Live Activity para gastos del correo del banco · Parte 1: servidor

El gasto que llega por el correo del banco abre una tarjeta en la pantalla bloqueada para aprobarlo rápido, como Apple Pay.
Si pasan 5 minutos sin usarla, se cambia por el aviso de siempre, que al mantenerlo pulsado también deja aprobar.

## Qué se hizo

- Las tres rutas para la app: con qué abrir la tarjeta, con qué retirarla y «ya se usó».
- El gasto del correo abre la tarjeta con Yala cerrada. Si no se puede, el aviso va en el acto, como hoy.
- A los 5 minutos sin usarla, el cron la retira y manda el aviso, una sola vez. Lo que falla por la red se reintenta 30 minutos.
- El aviso de un gasto lleva la categoría que deja aprobarlo desde él, y la cuenta y la categoría sugeridas. Los ingresos, igual que antes.
- Migración 0010 y bandera `LIVEACTIVITY_CORREO`, apagada en los dos entornos. Nada desplegado.
- 37 pruebas nuevas y la suite del gateway en verde. Seis cambios a propósito en las reglas clave, y las pruebas los detectan.

Contrato, ejemplos, límites y la **nota para Dan**: `docs/propuestas/live-activity-correo-banco/servidor.md`.
Sin capturas: esta parte no cambia nada visible.

## Decidido sin consultar (Paso 0, modo semi)

1. El aviso lleva además `yala.sugerencia` (cuenta y categoría): la ficha de la parte 2 las necesita y el aviso de hoy no las traía.
2. La plantilla admite `monedaPrincipal`, opcional, para que el monto corto de la isla salga como en Apple Pay.
3. Orden de botones «Editar» y «Guardar», y la referencia en el enlace de «Guardar», como en Apple Pay.
4. La tarjeta suena al llegar, como el aviso al que reemplaza.
5. Si faltan la cuenta y la categoría, una sola píldora «Elige en Yala», no dos iguales.
6. Con cuenta y sin categoría se ofrece «Guardar», como dice el contrato. Apple Pay ahí solo ofrece «Aprobar en Yala».
7. Sin comercio en el correo, el anuncio queda con el monto: «Gasto de S/ 25 en » no se puede arreglar en 16 idiomas.
8. La fila guarda el contenido del aviso hasta que sale o se usa: la app puede llevarse el borrador de la cola antes.
9. Los tokens de las tarjetas van en una tabla aparte, en la misma migración: con iPhone y iPad son dos tarjetas.
10. Un token de tarjeta que llega cuando ya se dio por cerrada la retira en el acto.
11. Un correo que no dice si es gasto o ingreso cuenta como gasto, igual que en la app.

## Fuera del `toca:`

- `gateway/src/mail/store.ts`: borrar la cuenta se lleva también las tarjetas y sus tokens.
- `.claude/rules/gateway-attest.md`: las tres rutas en el mapa de las que exigen App Attest.
- `docs/DECISIONS.md`: las tres decisiones de Jürgen de las 16:16 a las 16:32, pendientes de incorporar.
