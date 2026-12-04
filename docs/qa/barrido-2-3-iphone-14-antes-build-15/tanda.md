# Para probar tú en la build 15

Corta a propósito: lo demás ya pasó en el iPhone 14 con Yala Dev. **Antes de la build 15 tienen que entrar dos
arreglos** que el bot encoló aparte: el reparto de «Entre todos» en Dividir una boleta y «Solo crear mi cuenta» en
Grupos. Si en TestFlight las novedades de la build 15 no los nombran, las pruebas 2 y 3 no aplican.

## 1. Visto bueno de diseño (sin teléfono, por Frank, una pregunta por mensaje)

No es tanda del iPhone: Frank te manda cada pregunta con sus capturas.

| Card | Qué se pregunta | Capturas |
|---|---|---|
| Logos de suscripción en pagos planificados | ¿Se ven bien los logos en la lista, la línea de tiempo y el calendario, y echas de menos algún servicio? | `evidencia/02-*.png` |
| Sugerencias de descripción en Nuevo registro | ¿Son las que esperabas, en ese orden, y te parece bien que al tocar una ponga también la categoría y la cuenta? | `evidencia/01-*.png` |
| Yala IA: medio de pago en el chat | ¿Te parece bien que pregunte «¿registrar o preguntar?» antes del borrador, y que el borrador salga con Yape? | `evidencia/08-*.png` |

## 2. Activar Yala completo desde solo Grupos, con cuenta en la nube (4 min, en la build 15)

Por qué tú: el barrido no llegó a solo Grupos por el cuelgue de «Solo crear mi cuenta» (hallazgo H5), y el paso a la
nube con datos de verdad no se monta en el simulador. Si falla, la persona no puede empezar a usar su parte personal.

1. Con una cuenta **de prueba** sin datos: bienvenida › **Dividir gastos con amigos** › Entrar con Apple ›
   **Solo crear mi cuenta**. Esperado: entras a Grupos en segundos.
2. Ajustes › **Activar Yala completo** › cuenta en la nube.
3. Contesta las tres preguntas del chat (nombre, moneda, qué llevar).
4. Esperado: llegas al Panel con Primeros pasos «1 de 7» y sin cierre de la app.

## 3. Dividir una boleta, el reparto (2 min, en la build 15)

Por qué tú: confirmar en tu teléfono el arreglo del dinero mal repartido (hallazgo H2).

1. Compartido › **Dividir un ticket** › Fotos: una boleta con varias líneas.
2. Personas: tú, **Nero** y otra.
3. Escribe o dicta: «Nero paga el ceviche y el resto entre todos». **Repartir**.
4. Esperado: en «A cada uno» las tres personas pagan su parte de lo compartido; Nero, además, el ceviche.

## Lo que se queda y por qué

| Card | Qué la retiene |
|---|---|
| Logos de suscripción, sugerencias de descripción, medio de pago en Yala IA | Visto bueno de diseño de Jürgen (§1) |
| Dividir una boleta más clara | Espera el arreglo del reparto (H2); prueba 3 |
| Grupos › «Solo crear mi cuenta» (card nueva) | Espera su arreglo (H5); prueba 2 |
| Gateway «D1 overloaded», goldens del gateway, tokens de IA | Despliegue o credenciales de Dan; no son pruebas de la app |
| Conector MCP en producción, telemetría propia, mezcla de los reels, Yala web en producción | Sin prueba posible; el encargo dice no tocarlas |
