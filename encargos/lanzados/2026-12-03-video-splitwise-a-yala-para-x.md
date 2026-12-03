marketing
# Video horizontal para X: «Deja Splitwise, usa Yala» (flujo de un usuario nuevo que solo usa grupos)
---
toca: marketing/biblioteca/reels/splitwise-a-yala/, marketing/biblioteca/INDICE.md
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Jürgen quiere un video promocional y a la vez tutorial, para X y para mandarlo por sus grupos de WhatsApp. Su intención: que quien usa Splitwise se pase a Yala. Quien lo recibe arranca en contexto limpio: todo lo que importa está aquí.
Es un video para marketing (carpeta marketing), no cambia código de la app.

## Formato
- Horizontal 16:9, 1600×900, mp4 listo para X.
- Sin voz. Texto en pantalla en español neutro latinoamericano, simple y claro. Música suave sin letra, libre de derechos, como en los reels de conectores.
- Modo oscuro y colores actuales de marca (no romper el estilo del resto de piezas).
- Duración orientativa: 60 a 90 s. El gancho cabe en los primeros 3 s.
- Datos de ejemplo ficticios: nombres inventados (Ana, Luis, Caro), montos en soles (S/). Nada real de Jürgen ni de otras personas.
- Nunca términos internos de la app (p. ej. «Bandeja») ni jerga técnica. Lenguaje que entienda alguien que no usa Yala.

## Qué se pide (guion por escenas)
Todo lo que sale de la app se graba de la app real (rama `2.3.1` tal como esté en `origin/2.3.1` al empezar: `git fetch` y actualiza antes de grabar; Jürgen decidió que el video salga ya y se vuelve a tocar después si algún cambio visual posterior lo desfasa). Validar nombres y pantallas contra el código y las cadenas es-419 de esa rama, no de memoria. Si una pantalla no existe tal cual, no la inventes: usa una tarjeta de texto del video y dilo en el cierre.

1. Gancho (0–3 s). Tarjeta de texto: «¿Aún usas Splitwise?» y debajo «Prueba Yala».
2. Bienvenida. Mostrar la pantalla de inicio y elegir la opción «Dividir gastos con amigos» (la opción de dividir; también existe la pregunta «¿Solo vienes a dividir gastos? Empieza por aquí»). Verificar en la app cuál es el camino real de un usuario nuevo que solo quiere grupos y grabar ese.
3. Entrar con Google. Mostrar el inicio de sesión con Google y qué ve el usuario al entrar (la pantalla de grupos recién abierta).
4. Pregunta «¿Vienes de Splitwise?». Es lo más común en Perú. Va como tarjeta de texto del video (no existe como pantalla de la app con ese texto; si existe una equivalente, úsala). Respuesta simple: «Crea el grupo con el mismo nombre».
5. Crear el grupo con el mismo nombre que tenía en Splitwise (asistente de grupo: nombre, y lo demás por defecto, rápido).
6. Saldos iniciales (ESTE ES EL CAMINO DEL VIDEO; DECISIÓN DE JÜRGEN 3-dic: NO mostrar ni mencionar la importación de archivos de Splitwise o Tricount, porque puede fallar. El usuario empieza escribiendo sus saldos iniciales). Mostrar cómo meter lo que ya se debe: «Saldos iniciales» con «Quién debe», «A quién», monto y «Añadir saldo inicial». Ejemplo: Caro te debe S/ 140, tú le debes S/ 60 a Luis. Mostrar que el saldo del grupo queda igual que en Splitwise.
7. Tarjeta: «Listo. Ahora ya puedes empezar a registrar en Yala.»
8. Registro manual en el grupo. Mostrar la pantalla de gasto manual del grupo: monto, quién pagó, cómo se divide, y cómo cambiar de grupo.
9. Ventajas frente a Splitwise (cada una con un ejemplo rápido de 4 a 6 s):
   a. Registros ilimitados.
   b. Registro con imagen (foto del recibo).
   c. Registro con voz (ejemplo corto, dicho en la app, sin voz del video).
   d. Registro con Yala IA.
   DECISIÓN DE JÜRGEN (3-dic): todo lo de grupos es GRATIS. En el video no aparece «Yala Pro», ni candados, ni mención de pago: se muestra todo como gratis y se puede decir «Todo en grupos es gratis». Antes de grabar, comprueba en la app que registrar con imagen, voz y Yala IA dentro de un grupo funciona sin Yala Pro para una cuenta nueva sin suscripción. Si algo de eso sí pide Pro, NO lo escondas ni lo muestres como gratis: déjalo fuera del video y avisa a Lola en el cierre (Necesita de ti). No afirmar cosas concretas sobre límites de Splitwise que no estén verificadas; basta con mostrar lo que Yala sí hace sin límite.
10. Dividir una boleta (la pieza fuerte). Mostrar «Dividir una boleta»: el texto de la app dice «Reparte con quien sea, aunque no use Yala». Explicar con texto que no hace falta que los demás estén en Yala, que sirve para cualquier boleta (no solo de restaurantes), que se reparte entre todos los que estén ahí y se comparte fácil por WhatsApp con la imagen para compartir («Compartir imagen»). Mostrar el momento de compartirlo por WhatsApp (con un chat ficticio).
11. Cierre. «Deja Splitwise. Usa Yala.» con logo y «Descárgala en el App Store» (enlace https://apps.apple.com/app/id6758253109 en el texto de acompañamiento, no dentro del video).

Entregar también: un texto corto para el post de X en español neutro simple, listo para pegar (con emoji Unicode real, sin shortcodes), y el mismo texto pensado para reenviar por WhatsApp.

## Qué NO hay que tocar
- No cambiar código de la app ni el contenido del App Store.
- No mostrar «Traer un grupo de Splitwise o Tricount» ni exportar CSV de Splitwise: ni en pantalla ni en texto.
- No usar piezas o capturas viejas ni material de versiones anteriores.
- No publicar en ninguna red: Jürgen publica el video en X él mismo. Solo se entrega el archivo.

## Cómo se sabe que está bien
- El mp4 horizontal 1600×900, sin voz, se ve completo y legible, modo oscuro, marca consistente.
- Cada pantalla mostrada coincide con la app de `origin/2.3.1` al grabar y cada afirmación está verificada.
- Se entrega el mp4 y una hoja de contactos visual de las escenas en la biblioteca de la Max, bajo `~/Claude/marketing/biblioteca/` en una carpeta nueva (por ejemplo `reels/splitwise-a-yala/`), más el texto del post.
- Cierra sola: terminar con `/cerrar-total` (no hay decisión vital; si surge una duda de contenido real, preguntar a Jürgen).
- Reglas de la Mini si se usa simulador: un solo simulador a la vez y apagarlo al terminar; el cierre deja la máquina limpia.

## Orden, permisos y card
- Jürgen (3-dic): primero iba último, pero a las 10:05 pidió que salga ya, con prioridad 1 y solo en la Max, para no demorar. Graba sobre lo que haya en `origin/2.3.1` y en el cierre lista qué pantallas podrían cambiar con lo que aún está en cola (bandeja, lotes de hallazgos).
- Si en la Max necesitas simulador, puedes usar un segundo (tope 2 en la Max, 1 en la Mini) o el iPhone 14 por Device MCP; apágalos al terminar.
- Card del tablero: «Video para X: deja Splitwise y usa Yala (flujo de grupos para un usuario nuevo)» (a nombre de Lola, backlog). Enlázala y muévela con `tablero`; cualquier ticket nuevo lleva su card.
- Sin firma de IA en commits ni PR. El cierre incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada») y el informe como Página.

## Paso 0 — decisiones (resueltas por Lola en semi; el vídeo lo aprobó Jürgen el 3-dic)

## Decidido

| Decisión | Por qué |
|---|---|
| Plantilla nueva `_fuente/splitwise/video-largo.mjs`, hija de `semana7/reel-s7.mjs` | La de los reels es una sola toma de 15-25 s; este vídeo alterna tarjetas de texto y tomas del teléfono durante 60-90 s. Mismo set B: navy, estrellas, índigo subrayado, halo, logo e insignia |
| 1600×900 nativo, 30 fps, H.264 + AAC | Lo pide el encargo; X lo acepta. Los reels X de la biblioteca son 1920×1080 |
| Música «Pop Track 03» (Mixkit, licencia libre), la de los reels de conectores, a −5,1 dB y con fundidos | El encargo pide la misma que en los conectores; dura 96,9 s, cubre el vídeo entero |
| Cuenta nueva SIN `-uitest-pro` | El encargo pide comprobar que grupos funciona gratis para una cuenta nueva sin suscripción |
| El inicio de sesión con Google se muestra hasta el botón; la sesión se finge con `-uitest-fake-cloud-session-after` | Entrar de verdad con Google en el simulador metería una cuenta real (de Jürgen) en el vídeo. El gancho de la app abre Grupos como tras un inicio real |
| Nunca se ve «Traer un grupo de Splitwise o Tricount» | Decisión de Jürgen (3-dic): la importación puede fallar |

| En 2.3.1, en modo prueba, «Crear grupo» no abre (canal de grupos apagado): el asistente se graba con el build «Yala Dev» (Debug-Dev) | Es el mismo código del asistente; en Dev el canal está encendido bajo prueba. Crear de verdad exige una cuenta real en la nube |
| El grupo ya creado sale de la semilla de prueba de la app, editada en la base del simulador (`preparar-grupo.sh`): «Viaje a Máncora», celeste con avión | No hay forma de crear un grupo real sin una cuenta real. Nombres y montos ficticios |
| Seis miembros: Sofía (tú), Ana, Beto, Caro, Luis y Carla | Ana, Beto y Carla son los que reparte el recibo de ejemplo de la app; Caro y Luis, los del encargo para los saldos |
| En el asistente se elige «No, cada deuda aparte» | Así el saldo queda línea por línea, igual que «Caro te debe S/ 140, tú le debes S/ 60 a Luis» |
| La fila «Traer un grupo de Splitwise o Tricount» del paso 1 se tapa en negro en el montaje | La app la enseña siempre en ese paso y no hay ajuste para ocultarla |
| Foto, voz y Yala IA usan el gancho `-uitest-receipt-split cusco` (respuesta fija, sin red) | En el simulador la IA no lee de verdad; es la pantalla real con datos de ejemplo |
| «Dividir una boleta» con Carla, Martín y Rocío | Son los de la boleta de ejemplo de la app (cevichería) |
| WhatsApp: chat ficticio dibujado aparte, sin logos | WhatsApp no existe en el simulador |
| «Registros ilimitados» solo se dice de los gastos | Foto, voz y Yala IA en grupos son gratis sin pantalla de Pro, pero con un cupo de 5 lecturas al día (50 con Pro), medido en el código |

## Asumido sin preguntar

- Duración final 91,5 s (el encargo dice 60-90 orientativo): cada escena del guion entra con tiempo para leer.
- El toque final de «Crear grupo» se dibuja sobre el resumen del asistente: en el simulador no puede completarse.
