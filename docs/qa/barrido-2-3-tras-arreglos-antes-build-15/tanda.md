# Para probar tú en la build 15

**Nada en el iPhone.** Las dos pruebas que dejó el primer barrido (activar Yala completo desde solo Grupos con cuenta en
la nube, y el reparto de «Entre todos» en Dividir una boleta) ya pasaron en el iPhone 14 con los arreglos: ver
`lista.md`. Ningún punto pendiente cumple a la vez «grave» y «no se puede probar sin ti».

## Visto bueno de diseño (sin teléfono, por Frank, una pregunta por mensaje)

Las mismas tres del primer barrido; no cambiaron. Capturas en
`~/Claude/entregas/2026-12-01-barrido-qa-2-3-iphone-14-antes-build-15/evidencia/`.

| Card | Qué se pregunta | Capturas |
|---|---|---|
| Logos de suscripción en pagos planificados | ¿Se ven bien los logos en la lista, la línea de tiempo y el calendario, y echas de menos algún servicio? | `02-*.png` |
| Sugerencias de descripción en Nuevo registro | ¿Son las que esperabas, en ese orden, y te parece bien que al tocar una ponga también la categoría y la cuenta? | `01-*.png` |
| Yala IA: medio de pago en el chat | ¿Te parece bien que pregunte «¿registrar o preguntar?» antes del borrador, y que el borrador salga con Yape? | `08-*.png` |

## El hallazgo que frena la build 15

H7 (los gastos de grupo traídos al activar Yala completo desde solo Grupos cambiaban de forma al volver a entrar y
pasaban a la Bandeja) se consultó al bot. Decisión de Jürgen (16:14): la build 15 espera el arreglo. Está hecho y
probado en el iPhone 14 en esta misma sesión, en su propio PR a 2.3 (https://github.com/jur211296/Yala/pull/1275, en cola de auto-merge); la build 15 sale cuando ese PR y los dos arreglos de la mañana entren.

## Lo que se queda y por qué

| Card | Qué la retiene |
|---|---|
| Logos de suscripción, sugerencias de descripción, medio de pago en Yala IA | Visto bueno de diseño de Jürgen |
| Dividir una boleta más clara | Solo que su arreglo entre en 2.3 (probado en el iPhone 14) |
| Gateway «D1 overloaded», goldens del gateway, tokens de IA | Despliegue o credenciales de Dan; no son pruebas de la app |
| Conector MCP en producción, telemetría propia, mezcla de los reels, Yala web en producción | Sin prueba posible |
