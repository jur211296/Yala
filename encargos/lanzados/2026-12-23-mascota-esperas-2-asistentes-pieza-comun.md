Yala
# Mascota 2/4: una pieza común «La Gota pregunta» para los asistentes y el chat
---
card: YAL-726
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-ui: si
toca: Yala/App/Views/Onboarding/WelcomeConversationView.swift, Yala/App/Views/Onboarding/PrimerosPasos/TutorialQuestionPieces.swift, Yala/App/Views/Onboarding/PrimerosPasos/FirstAccountFlowView.swift, Yala/App/Views/Shared/AsistenteCreacion/AsistenteCreacionView.swift, Yala/App/Views/Shared/AsistenteCreacion/AsistenteCreacionPiezas.swift, Yala/App/Views/Chat/Guiados/ChatGuidedFlowCard.swift, Yala/App/Views/Chat/Guiados/ChatGuidedCreateFlowCard.swift, Yala/App/Views/Chat/Guiados/ChatGuidedGroupFlowCard.swift, Yala/App/Views/Shared/MascotaPregunta/, Yala/Resources/de.lproj/MascotaPregunta.strings, Yala/Resources/en-GB.lproj/MascotaPregunta.strings, Yala/Resources/en.lproj/MascotaPregunta.strings, Yala/Resources/es-419.lproj/MascotaPregunta.strings, Yala/Resources/es-AR.lproj/MascotaPregunta.strings, Yala/Resources/es-ES.lproj/MascotaPregunta.strings, Yala/Resources/es.lproj/MascotaPregunta.strings, Yala/Resources/fr.lproj/MascotaPregunta.strings, Yala/Resources/it.lproj/MascotaPregunta.strings, Yala/Resources/ja.lproj/MascotaPregunta.strings, Yala/Resources/nl.lproj/MascotaPregunta.strings, Yala/Resources/pl.lproj/MascotaPregunta.strings, Yala/Resources/pt-BR.lproj/MascotaPregunta.strings, Yala/Resources/pt-PT.lproj/MascotaPregunta.strings, Yala/Resources/pt.lproj/MascotaPregunta.strings, Yala/Resources/zh-Hans.lproj/MascotaPregunta.strings, YalaTests/MascotaPregunta/, tickets/done/mascota-esperas-2-asistentes-pieza-comun.md
---

Escrito: 2026-12-23. Jürgen autorizó encolarlo ese día («Si»).

## Contexto común a las cuatro sesiones de la mascota

Jürgen aprobó el 22-dic-2026 las maquetas de la mascota (la Gota) en la Bandeja vacía, las esperas y los asistentes, y el orden de construcción en cuatro sesiones aparte. Esta es la sesión 2 de 4. La decisión completa, con lo elegido en cada vuelta, está en `docs/propuestas/2026-12-22-maquetas-bandeja-y-esperas/decision.md` (léela entera). Las maquetas están en la misma carpeta: `index.html` (lienzo), `project/<código>.dc.html` (cada pantalla) y `referencias/`.

Reglas que valen para todas:
- Con la mascota apagada, la pantalla queda como hoy. Con «Reducir movimiento», la Gota quieta.
- La Gota grande va con `.mascotaContexto(.bienvenida)`. 160 pt es un lado nuevo (hoy el mayor es `MascotaLado.grande`, 96 pt, en `Yala/App/DesignSystem/Mascota/MascotaReglas.swift`).
- Textos nuevos: en los 16 idiomas, en una tabla `.strings` **nueva y propia de esta sesión** (el proyecto usa grupos sincronizados, así que los archivos nuevos entran solos). No edites tablas de textos que ya existen si puedes evitarlo.
- Piezas nuevas de la Gota (tamaños, animaciones, dibujos): en una carpeta nueva propia de esta sesión. No cambies `MascotaReglas.swift`, `MascotaGota.swift`, `MascotaPose.swift` ni otras piezas comunes de la mascota salvo que sea imprescindible; si lo es, haz el cambio mínimo y dilo en el cierre.
- Las sesiones 1, 3 y 4 trabajan sobre otras pantallas. Respeta el diseño aprobado; no hace falta volver a pedir aprobación de diseño.
- Capturas de antes y después (claro y oscuro) de cada pantalla, dejadas en `capturas/` del worktree y subidas a la card al cerrar.

## Qué hay que hacer

Cuarta y quinta vuelta de la decisión: Jürgen eligió **«La Gota pregunta»** (al lado, con su globo) y la quiere en los tres marcos a la vez, y también dentro del chat.

1. **Pieza común nueva** en `Yala/App/Views/Shared/MascotaPregunta/`: la Gota (72 pt) hace la pregunta en su globo, tramos y «2 de 4» arriba, la tarjeta de lo que se crea siempre a la vista y una sola fila de opción. Al final la Gota celebra (`loHizo`); en el resumen, `propone`. 72 pt pasa del tope de 64 en uso (`MascotaReglas.topeEnUso`): decide dentro de la pieza si va con `.bienvenida` o se queda en 64, sin cambiar `MascotaReglas.swift`, y anótalo.
2. **Los tres marcos de hoy** usan la pieza común:
   - `WelcomeConversationView` (la bienvenida; el `OnboardingView` de siete pasos es el viejo y solo queda en `FullModeActivationView.legacyOnboarding`).
   - `TutorialQuestionScreen` (Primeros pasos, en `TutorialQuestionPieces.swift`; `FirstAccountFlowView` lleva su copia de la cabecera).
   - `AsistenteCreacionView` y sus piezas (cuenta, presupuesto, pago, préstamo, grupo, favorito).
   - La tarjeta de «Nuevo presupuesto» ya existe (`FirstBudgetCardPreview`); las de pago y cuenta también; faltarían las de grupo y favorito.
3. **Dentro del chat** (E4): `ChatGuidedFlowCard`, `ChatGuidedCreateFlowCard` y `ChatGuidedGroupFlowCard` (presupuesto, pago, cuenta, categoría, favorito, grupo, deuda de antes y gasto de grupo). La misma forma, sin la caja con borde: tarjeta de lo que se crea con sus tramos, la Gota que pregunta y las opciones a todo el ancho. La frase de entrada («Armemos tu presupuesto…») pasa al globo de la primera pregunta: así hay una Gota, no la firma y otra más. Al crear, la Gota celebra (`loHizo`) en lugar del ✓.
4. **No cambia:** preguntas, orden, textos, qué avanza solo y qué pide «Siguiente», «Usar formulario», los valores sugeridos; en el chat, «Ahora no», «Cambiar», «Lo dijiste tú» y los textos.
5. Pruebas nuevas en `YalaTests/MascotaPregunta/` de la pieza común (paso actual, tramos, celebración al final) y del cableado en los marcos.
6. Deja la nota del trabajo en `tickets/done/mascota-esperas-2-asistentes-pieza-comun.md`.

## Qué NO hay que tocar

- La lógica de cada asistente (qué pregunta, qué guarda) ni sus textos.
- La Bandeja vacía, el conciliador y «Empieza con tu último mes» (sesión 1), la voz, la foto y el aviso del banco (sesión 3), y entrar a tu cuenta, iCloud, nube, divisa e invitación (sesión 4).
- La opción descartada de la Gota de 116 pt arriba.
- `gateway/`, `webapp/` y `Web/`.

## Cómo se sabe que está bien

La bienvenida, Primeros pasos, los asistentes «Nuevo…» y las preguntas guiadas del chat usan la misma pieza «La Gota pregunta», con la tarjeta de lo que se crea a la vista, y la Gota celebra al final; las preguntas, el orden y los textos siguen iguales; con la mascota apagada se mantiene una forma usable sin la Gota. Pruebas nuevas en verde, capturas de antes y después en claro y oscuro iguales a las maquetas E1 a E4, y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Gate después del CI del PR anterior: justo antes del gate, mirar si el PR anterior sigue en CI. Si sigue, esperar a que entre y rebasar una sola vez, con el simulador apagado. Si `2.4` no se movió, seguir de frente. Si ese CI falla, no esperar: rebasar con lo que haya y seguir.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

Decisiones tomadas antes de escribir código (sin nadie delante; ninguna es vital):

1. **Tamaño de la Gota: 72 pt con `.mascotaContexto(.bienvenida)`, dentro de la pieza.** Es la que hace la pregunta, no un avatar. `MascotaReglas.swift` no cambia. Como `.bienvenida` no la esconde con texto de accesibilidad, la pieza lo hace ella: con esos tamaños la pregunta va sola, como con la mascota apagada.
2. **Mascota apagada:** misma cabecera con tramos, misma tarjeta y mismas opciones; la pregunta va suelta, sin globo ni Gota. En el chat la burbuja de entrada sigue siendo la de hoy.
3. **Una sola fila de opción** (`MascotaPreguntaOpcion`). `TutorialOptionButton`, `AsistenteOpcion`, la de la primera cuenta y la de la bienvenida pasan a usarla y conservan su firma y sus identificadores.
4. **La tarjeta siempre a la vista en los asistentes «Nuevo…»** pide que cada uno la pase al marco: `AsistenteCreacionView` gana un hueco `tarjeta` y otro `celebracion`. Toca los cinco asistentes concretos, que no están en `toca:`; es lo mínimo (pasar la tarjeta que ya pintaban en el resumen y avisar al crear). Nadie más los toca (`turno_merge.py ver`).
5. **La celebración de «Nuevo…»** dura lo que el saludo de la Gota (1,4 s) y la hoja se cierra sola, sin botón nuevo. Con la mascota apagada se cierra al momento, como hoy.
6. **En el chat, una Gota:** con la mascota encendida, el mensaje de entrada no pinta su burbuja ni su firma y su texto pasa al globo de la primera pregunta. Pide un cambio mínimo en `ChatMessageBubble.swift` (fuera de `toca:`).
7. **Preguntas, orden y textos:** iguales. Textos nuevos solo los de la pieza («2 de 4» y la celebración), en `MascotaPregunta.strings` en los 16 idiomas.
