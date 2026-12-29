---
id: 2026-12-28-web-rediseno-13-yala-ia-entrada-cuentas-y-ajustes
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pieza 13 de 14 del rediseño de app.yala-app.pe aprobado por Jürgen el 28-dic-2026 (tickets/done/maquetas-rediseno-app-web.md). Card YAL-813.
---
# App web: Yala IA, la entrada, Cuentas y Ajustes

**Qué cambia para quien usa la web.** Al entrar, la Gota da la bienvenida a un lado y los accesos quedan al otro. En Yala IA, la Gota saluda, acompaña cada respuesta y piensa mientras llega la siguiente. Cuentas es una sola lista limpia y Ajustes se recorre en la mitad de alto.

## Qué quedó hecho

- **Yala IA:** sin título ni ícono con degradado. Las preguntas sugeridas que faltan por hacer quedan encima de la caja; en el celular, durante la conversación, corren de lado. Si la IA falla, lo dice la Gota, con «Reintentar».
- **Entrada:** dos columnas, sin tarjeta; en el celular la Gota va arriba. Siguen Apple (ahora en negro), Google, el iPhone y la casilla de equipo compartido. El QR, el alta y los avisos usan lo mismo; con el QR o el alta, el celular esconde a la Gota para que quepan.
- **Al cargar:** quien ya entró ve la Gota esperando, no la entrada por un instante.
- **Cuentas:** una tarjeta con rayas, como Grupos, y lo elegido en tinte. El detalle empieza por el saldo. Un pago vencido va en ámbar. Sin cuentas, la Gota ofrece crear la primera.
- **Ajustes:** dos columnas en ventana ancha. La tarjeta de perfil es neutra mientras no elijas color ni fondo; si elegiste, se respeta. El interruptor de la Gota sigue en «En esta web».
- Las tres hojas de estilo usan los seis tamaños de letra, sin degradados. Textos nuevos en los 16 idiomas.

## Para las piezas que siguen

- `Shell.tsx`: `sinTitulo` dice qué pantallas dejan el título solo para los lectores de pantalla (Panel y Yala IA).
- `test/ia-cuentas-ajustes-rediseno.test.ts` cuida degradados, tamaños de letra e índigo relleno en estas hojas.

## Comprobado

Con el arnés local, sin staging: antes y después en claro y oscuro a 1440, 900 y 390 px. Además: alemán a 1121, 390 y 320 px, Liquid Glass con la Gota oculta, una conversación larga, la IA caída, una tarjeta con el pago vencido, una cuenta sin cuentas y el alta. No se probó el inicio de sesión real con Apple o Google ni se desplegó.
