Yala
# Usar un audio ya grabado en el iPhone: «Elegir un audio» en la hoja de voz y notas de voz desde Compartir
---
card: YAL-941
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
toca: Yala/App/Views/Voice/VoiceRecordingView.swift, Yala/App/Logic/AudioCompartido/AudioCompartidoLogic.swift, YalaShare/ShareViewController.swift, YalaShare/Info.plist, Yala/App/Logic/SharedImageRecoveryGate.swift, Yala/App/Models/AppRouter.swift, Yala/Utils/L10n+AudioYaGrabado.swift, YalaTests/AudioYaGrabadoIphone/, YalaUITests/AudioYaGrabadoIphone/, tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md, tickets/backlog/2026-12-30-audio-ya-grabado-iphone.md, tickets/done/2026-12-30-audio-ya-grabado-iphone.md
---

## Contexto

Escrito el: 2026-12-30. Trabaja sobre `origin/2.4`; es para la versión 2.4 y el PR va a la rama `2.4`. Card YAL-941.

La auditoría de paridad entre el iPhone y Yala web encontró cosas que hoy solo se pueden hacer en la web. La sesión «Llevar al iPhone importar eligiendo columnas, y revisar la captura de la web» (card de origen, PR #1820) dejó cuatro propuestas de diseño en https://claude.ai/artifact/7aovhHYYKuUzvDG1bpucmz. El ticket `tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md` describe cada diferencia.

Jürgen eligió el 30-dic-2026 (decisión registrada 01MB4QSVY0VZXGY2SE67SBFPAB):

- **NUEVO-49 Usar un audio ya grabado: opción C, las dos.** «Elegir un audio» en la hoja de voz, y recibir notas de voz desde Compartir (la extensión para compartir de Yala). Los dos caminos terminan en la misma pantalla de revisión.

Hoy en el iPhone: la hoja de voz (`Yala/App/Views/Voice/VoiceRecordingView.swift`) solo graba en el momento. Una nota de voz de WhatsApp con un gasto se lee en la web, no en la app. En la web hay un botón para subir un archivo de audio (`webapp/src/client/app/apuntar/CapturaIA.tsx`). La extensión `YalaShare` hoy solo recibe fotos y PDF (`YalaShare/Info.plist`, regla de activación; `YalaShare/ShareViewController.swift`), y la app los recoge al abrirse.

## Qué se pide

1. **«Elegir un audio» en la hoja de voz.**
   - En la hoja de voz, agrega un botón «Elegir un audio» que abre Archivos para elegir un archivo de audio (los formatos que iOS sabe leer: m4a, mp3, wav, aac, ogg/opus si el sistema lo permite; si algún formato común de WhatsApp no se puede leer, dilo con un mensaje claro).
   - El audio elegido se transcribe y se lee con el mismo camino que una grabación en vivo, y termina en la misma revisión («Esto leí») con los mismos borradores, límites del plan y permisos de IA que la voz grabada.
   - Mientras se lee, muestra el nombre del archivo («Leyendo «Nota de voz.ogg»») con la onda, como en la maqueta.

2. **Notas de voz desde Compartir.**
   - Yala aparece en la hoja «Compartir» de iOS cuando se comparte un audio o una nota de voz (por ejemplo desde WhatsApp o Notas de Voz). Agrega los tipos de audio a la regla de activación de `YalaShare/Info.plist` sin quitar fotos ni PDF.
   - La extensión guarda el audio en el contenedor compartido, como hace hoy con fotos y PDF, y abre o deja abrir Yala, que lo lee por el mismo camino del punto 1 y llega a la misma revisión.
   - Si se comparte algo que no es audio, foto ni PDF, sigue el comportamiento de hoy.
   - Si abrir Yala desde la extensión necesita tocar el enrutador (`AppRouter.swift`) o la recuperación de compartidos (`SharedImageRecoveryGate.swift`), haz el cambio mínimo.

3. **Lógica común.** La detección del tipo, la validación del archivo (tamaño o duración máxima igual a la de la voz grabada, formato legible) y la conversión a lo que espera la transcripción van en `Yala/App/Logic/AudioCompartido/AudioCompartidoLogic.swift`. Si la extensión no puede compilar ese archivo, comparte solo lo mínimo.

4. **Diseño y textos.** Usa Mobbin como referencia (grabar audio; subir archivos). Antes de diseñar, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Si no tienes el conector de Mobbin, usa sus páginas públicas. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas, en un archivo de textos propio del área o en `Yala/Utils/L10n+AudioYaGrabado.swift`.

5. **Pruebas.** Nuevas en `YalaTests/AudioYaGrabadoIphone/`: reconocer un audio por tipo y extensión, rechazar un formato no legible o demasiado largo con su mensaje, y que un audio compartido llegue al mismo punto que uno elegido. Interfaz en `YalaUITests/AudioYaGrabadoIphone/`: el botón «Elegir un audio» aparece en la hoja de voz. Prueba en el simulador, si puedes, compartir un audio de muestra a Yala. Corre también las pruebas existentes de voz y de la extensión. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos. Deja capturas de antes y después en `capturas/audio-ya-grabado-iphone/`.

6. **Entrega.** Arranca ya sobre `origin/2.4` y trabaja en ella. No esperes el CI ni el merge de otros PR. Actualiza tu rama sobre la base una sola vez antes de abrir el PR. Anota en `tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md` lo hecho de NUEVO-49; ese ticket tiene además NUEVO-15, NUEVO-36 y NUEVO-58 en otras sesiones: muévelo a `tickets/done/` solo si las cuatro quedaron hechas. Deja tu nota en `tickets/done/2026-12-30-audio-ya-grabado-iphone.md`. Abre un solo PR hacia `2.4` con `Part of YAL-941` en el cuerpo y déjalo en integración automática. Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Si el cambio toca permisos, entitlements o la configuración de la extensión, dilo en la sección «Despliegue» del PR.

7. **Preguntar, no saltar.** Lo ya decidido por Jürgen se aplica sin volver a preguntar. Si algo no se puede hacer como se pide o hace falta una decisión de producto que no esté aquí, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación.

## Qué NO hay que tocar

- La web (`webapp/`), salvo leerla como referencia.
- Recibir fotos y PDF desde Compartir, que debe seguir igual.
- El dictado de Dividir una boleta y el chat de Yala IA.
- No despliegues nada ni apliques SQL. No uses datos reales de usuarios ni audios personales.

## Cómo se sabe que está bien

- En la hoja de voz hay «Elegir un audio»; al elegir una nota de voz, se lee y llega a la misma revisión que una grabación en vivo.
- Al compartir una nota de voz desde otra app, Yala aparece en «Compartir», y al elegirla se lee y llega a esa misma revisión.
- Compartir fotos y PDF a Yala sigue igual.
- Un archivo que no se puede leer muestra un mensaje claro y no deja un borrador vacío.
- Las pruebas nuevas y las existentes relacionadas pasan, y el PR hacia `2.4` quedó abierto.

## Cierre

Cierra la card YAL-941 con `tablero cerrar --evidencia <carpeta>`, con el PR y las capturas. El resumen de cierre incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Di si cambió algún permiso, entitlement o la configuración de la extensión. Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Deja el PR abierto con auto-merge y termina con `/cerrar-total`.

---

## Paso 0 — decisiones

> Modo nocturno: todo es reversible y va con la recomendación. Ninguna decisión vital.

**D1 · Duración máxima** → 2 minutos (`VOZ_MAX_SEGUNDOS` de la web). La grabación del iPhone no tiene tope propio, así que el único tope de «voz grabada» que existe en el producto es ese. Además, 50 MB de archivo, para no abrir un audio de horas.

**D2 · Formato que viaja** → Todo audio se convierte a lo mismo que graba la app (AAC, 16 kHz, mono). Así el servicio recibe siempre lo mismo y no hay que tocar la transcripción. iOS lee OGG/Opus, el formato de WhatsApp (medido con archivos de muestra).

**D3 · Dónde espera lo compartido** → En su propia carpeta del contenedor compartido (`PendingAudio/`), no en la de fotos: la recuperación de fotos y PDF no cambia.

**D4 · Cómo llega a la hoja** → Un enlace (`shared-audio`) y un aviso del enrutador (`presentSharedAudio`) propios, gemelos de los de la foto: misma puerta Pro, mismo consentimiento, misma recuperación al volver a la app. Obliga a tocar más archivos que los del `toca:` (enrutador, arranque, Panel, proyecto de Xcode); nadie más los tiene.

**D5 · La grabación mientras se elige** → Se pausa al abrir Archivos. Si la persona cancela, sigue donde estaba; si elige, lo grabado se descarta.

**D6 · La práctica guiada y la prueba de cortesía** → Sin «Elegir un audio»: ahí se aprende a dictar y la hoja ya va justa de alto.

**D7 · Varios audios a la vez** → Uno por vez, como el PDF.
