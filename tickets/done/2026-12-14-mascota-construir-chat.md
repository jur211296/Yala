---
id: 2026-12-14-mascota-construir-chat
status: done
priority: medium
area: chat-assistant
created: 2026-12-14
updated: 2026-12-15
card: YAL-448
source: "Pieza 2 de 11 de la construcción de la mascota Yala IA (ticket 2026-12-14-mascota-yala-construir, card YAL-439). Decisiones finales de Jürgen del 14-dic-2026, 20:40."
---

# Mascota Yala IA en el chat: avatar junto a su burbuja y sugerencias sobrias

Card: [YAL-448](https://linear.app/yala-pe/issue/YAL-448). Construcción completa: `tickets/backlog/2026-12-14-mascota-yala-construir.md`.
Maquetas: `docs/propuestas/2026-12-14-mascota-yala-fiel/` (puntos 5, 9, 10 y 12).

## Hecho cuando

- Punto 9 (opción A): avatar animado de Yala IA a la izquierda de cada mensaje suyo; saluda una vez al abrir y piensa
  mientras responde; las tres sugerencias pasan a píldoras chicas grises bajo el saludo, con el color solo en el icono.
- Punto 10: solo el avatar junto a «Confirma los registros»; las tarjetas de borrador no cambian.
- Punto 12: la mascota pensando entre la pregunta y la respuesta; cara de «Uy» en lugar del triángulo si el servicio falla.
- Punto 5: Yala IA pone la oreja junto a «Escuchando…» y se mueve con la voz.
- Se apaga solo con el interruptor maestro; con texto grande la burbuja baja a su línea; «Reducir movimiento» no anima.
- Textos en los 16 idiomas (tabla `MascotaChat`) y pruebas en `YalaTests/MascotaChat/`.

## Resolución (2026-12-15)

### Qué cambia para quien usa Yala

- **Chat de Yala IA**: cada mensaje de Yala IA lleva la Gota chica a su izquierda, como la foto de un contacto. Al abrir
  el chat saluda una vez (un ciclo de 4,8 s) y queda quieta; mientras prepara la respuesta, piensa junto a los puntos.
  Solo una se mueve a la vez.
- **Saludo**: «Apunta un gasto», «Pregunta por tus finanzas» y «Crea conversando» dejan de ser botones grandes de color
  y pasan a píldoras chicas (la letra y el aire de los chips del borrador) sobre la superficie de los controles del
  contenido, con el color solo en el icono. Fluyen en líneas y se alinean con la burbuja del saludo.
- **Respuestas con opciones y borradores**: la ficha de opciones y las tarjetas de borrador se corren para alinearse con
  la burbuja. Las tarjetas no cambian.
- **Servicio caído**: «Yala IA no está disponible» lleva la cara de «Uy» (56 pt, se mueve) en lugar del triángulo. El
  texto y «Reintentar», los de siempre.
- **Voz**: «Escuchando…» lleva a Yala IA poniendo la oreja; crece hasta un 12 % con el nivel de la voz. Mientras
  transcribe, piensa. En el dictado del chat y en el registro por voz.
- **Mascota apagada** (Ajustes › Yala IA, maestra): el chat y la voz se ven como antes, triángulo incluido, sin huecos.
- **Texto grande**: con un tamaño de accesibilidad el avatar va encima y la burbuja baja a su línea con todo el ancho; si
  el avatar no cabe (regla del componente: más de 64 pt), se esconde.
- **VoiceOver**: la mascota es decoración. El indicador de «pensando» se lee «Yala IA está preparando la respuesta»
  (antes no decía nada).

### Cómo está hecho

- `ChatYalaIARow` (en `ChatMessageBubble.swift`) pinta el avatar a la izquierda de lo que dice Yala IA, o el contenido
  solo. Lo pide el chat con el valor de entorno `chatMuestraAvatarYalaIA`, que solo pone `ChatSheetView`
  (`muestraMascota(en: .ia)`): el chat de Grupos y la vista previa de la bienvenida, que comparten burbuja e indicador,
  no cambian. `alineadoConBurbujaDeYalaIA()` corre lo que cuelga de un mensaje (`ChatYalaIALayout.sangria`).
- `YalaIAEscuchaTitulo` (en `EntryPhaseFeedback.swift`) es el título del dictado con la mascota; `EscuchaConLaVoz` la
  escala con la voz.
- Textos: tabla `MascotaChat` (`L10n+MascotaChat.swift`), 16 idiomas.

### Pruebas

- `YalaTests/MascotaChat/MascotaChatTests` (14 casos): el avatar solo donde se pide; la sangría sigue al avatar visible
  y es cero sin él o con la burbuja en su línea; la burbuja baja a su línea con tamaños de accesibilidad; el avatar se
  esconde si no cabe; la voz escala hasta 1,12 y nada con «Reducir movimiento»; los estados del chat son de la IA y solo
  los apaga la maestra; cableado (las tres piezas del hilo, píldoras sin blanco fijo ni `SolidIconTile`, identificadores
  de siempre, cara de «Uy» con el triángulo de respaldo, la oreja en los dos dictados); textos en los 16 idiomas.
- XCUITest ajustados al nuevo orden de lectura de las píldoras: `ChatInicioGuiadoUITests` y `YalaAILote14UITests`.

### Capturas (Yala Dev, simulador iPhone 17 Pro, iOS 27.2)

En `~/Claude/entregas/2026-12-14-mascota-construir-chat/evidencia/`: chat vacío (saludando y en reposo), respuesta con
opciones, pensando, respuesta con borrador, Yala IA proponiendo registros, servicio caído y voz; en claro, oscuro, texto
de accesibilidad (L) y con la mascota apagada. Los «antes» son las capturas reales de Yala Dev de las maquetas.

### Decidido sin consultar

- **Píldoras con la letra y el aire de los chips del borrador** (`labelSmall`, `DS.Chip`): a 15 pt las dos primeras
  sumaban ~396 pt para un hueco de 334 y salían una por línea; la maqueta las dibuja chicas y fluyendo. Quedan de ~27 pt
  de alto, por debajo de los 44 de Apple: la maqueta pide «chicas».
- **Superficie de las píldoras: `contentControlFill(Capsule())`** (blanca con sombra en claro, +12 % en oscuro), la de
  todo control dentro del contenido que se desplaza.
- **Colores del icono**: los de los botones de antes (rosa `emphasisPinkFill`, índigo `electricIndigo`), y el turquesa
  en su versión adaptativa (`incomeAmount`), que se lee sobre la superficie oscura.
- **Orden de las píldoras**: el de hoy (apunta, pregunta, crea). La maqueta las dibuja apunta, crea / pregunta.
- **«Saluda una vez»**: el estado «bienvenida» anima un ciclo y pasa a reposo quieto. El ciclo arranca en la fase del
  reloj, no al principio del gesto.
- **Avatares de los mensajes quietos** (reposo): la que se mueve es la del saludo, la del «pensando» o la del error.
- **Servicio caído**: la Gota mediana (56 pt) en el sitio del triángulo. Con texto de accesibilidad grande se esconde
  (regla del componente) y queda el texto.
- **Sin conexión** (wifi tachado) no cambia: no es un fallo del servicio.
- **Etiqueta de VoiceOver del «pensando»**: texto nuevo, en la tabla `MascotaChat`; también la oye el chat de Grupos,
  que comparte el indicador.
- **La voz crece hasta un 12 %** con el nivel; la animación de «escucha» del componente sigue igual.
- **Gate completo con el tope de pruebas de interfaz gastado en capturas** (criterio de Jürgen del 16-nov).

### Saltado o asumido sin preguntar

- **Sin línea de «Leyendo tus registros de diciembre…»**: el servicio de hoy no dice qué lee; queda la burbuja de puntos
  con la mascota pensando, como pide el encargo para ese caso.
- **Base**: el componente (pieza 1) no estaba en `origin/2.4` al empezar; se partió de su rama y se rebasó una vez sobre
  `origin/2.4` antes del PR.
- **Ampliaciones fuera del toca**: `Yala/App/Views/Voice/VoiceRecordingView.swift` (una línea: el título de «Escuchando…»
  del registro por voz, que es la pantalla de la maqueta n05), `YalaUITests/Flows/ChatInicioGuiadoUITests.swift` y
  `YalaUITests/Flows/YalaAILote14UITests.swift` (comprobaban que los tres botones iban uno debajo de otro; ahora, el orden
  de lectura), y `qa/coverage/` (chat-assistant, mascota-yala-ia y voice-recording-capture).
- **`ChatTransactionDraftCard.swift` no se tocó**: el avatar del punto 10 llega por la burbuja de «Confirma los registros».
- **El chat de Grupos, su captura de voz y el dictado de Dividir boleta** quedan sin mascota: ticket
  `2026-12-15-mascota-chat-de-grupos` (card [YAL-460](https://linear.app/yala-pe/issue/YAL-460)).
- **El conductor de capturas no se versiona**: queda en `~/Claude/entregas/2026-12-14-mascota-construir-chat/`.

### Encontrado

- Con texto de accesibilidad, la tarjeta de borrador del chat corta el nombre del registro a un carácter («T…»); ya pasaba.
- La primera prueba de interfaz tras arrancar el simulador cae sin llegar a `uitest_ready` (180 s): pasó en las cuatro
  tandas de capturas y en ninguna otra prueba.

### Lección

Una maqueta que dibuja «píldoras chicas» fija el tamaño de la letra: con la de los controles (15 pt) no fluyen en un
iPhone. Medir el ancho que ocupan antes de elegir la letra ahorra una vuelta de capturas.
