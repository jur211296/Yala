Yala
# Mascota 1/4: la Gota que habla (56 pt, a la izquierda, globo con cola) y la Gota viva sentada sobre el «+»
---
escrito: 2026-12-19
cierre: cierra-sola
esfuerzo: medium
card: YAL-620
release: no
toca: Yala/App/DesignSystem/Mascota/GotaQueHabla.swift, Yala/App/DesignSystem/Mascota/MascotaArnes.swift, Yala/App/DesignSystem/Mascota/MascotaGota.swift, Yala/App/Views/Shared/GotaVivaSobreElMas.swift, Yala/App/Views/Shared/BotonMas.swift, Yala/App/Views/Shared/FABStackView.swift, Yala/Utils/L10n+Mascota.swift, Yala/Resources/*.lproj/Mascota.strings, YalaTests/Mascota/, tickets/done/mascota-pieza-1-gota-que-habla-y-mas-vivo.md
---

Escrito: 2026-12-19, hora de Lima. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en `origin/2.4`.

Pieza 1 de 4 de la implementación de la revisión profunda de la mascota (card de la revisión [YAL-618](https://linear.app/yala-pe/issue/YAL-618/revisar-a-fondo-la-presencia-de-la-mascota-con-fable-y-mobbin), PR #1602, mergeado en 2.4). Jürgen aprobó las siete opciones recomendadas («todo lo recomendado está bien») y autorizó encolar la implementación (t2483u, «Encola ambos»). Card de esta pieza: [YAL-620](https://linear.app/yala-pe/issue/YAL-620). Unas 2 h.

Cadena: esta pieza es la base. Después vienen `mascota-pieza-2-vuelven-los-interrogantes` (3A), `mascota-pieza-3-ia-datos-y-chat` (4A + 5C) y `mascota-pieza-4-habla-en-cada-pestana` (7A), cada una dependiente de la anterior. Deja la pieza base limpia y reutilizable para ellas.

## Contexto
Jürgen (18-dic): «siento que [la mascota] no está tan presente como quisiera. Los (?) los regresaría, no me sirve tener a la mascota solo como botón. Cada cosa explicativa, insight, dato, output IA, ese tipo de cosas debería mostrar a la mascota pero NO enana, sino como a la izquierda como si fuera quien te habla, aconseja, etc. […] El botón de Yala IA de los FAB debería ser la mascota moviéndose».

Opciones aprobadas que cubre esta pieza:
- **1A.** La Gota que habla mide 56 pt, va a la izquierda y lleva globo.
- **2A.** El globo es del color de las tarjetas, con cola.
- **6C.** La Gota viva queda sentada sobre el «+».

## Qué se pide
1. **Pieza base «la Gota te dice»** (archivo nuevo `Yala/App/DesignSystem/Mascota/GotaQueHabla.swift`): Gota de 56 pt a la izquierda y, a su derecha, un globo con el mismo fondo y borde que las tarjetas de hoy, con una cola que apunta a la Gota (1A + 2A). Admite texto con partes destacadas, una acción opcional dentro o debajo del globo (como «Ver presupuesto ›» o «Ajustar» / «Dejar así» de las maquetas) y varios globos de la misma Gota si hace falta. La Gota que habla saluda al aparecer y se queda quieta. Respeta todas las reglas vigentes de abajo. Muéstrala en el arnés (`MascotaArnes.swift`).
2. **Gota viva sentada sobre el «+» (6C):** una sola pila: la Gota (48 pt, área de toque de 48 pt) se apoya sobre el «+» y al tocarla abre el chat de Yala IA; el «+» sigue abriendo su hoja. Siempre visible, sin sumar otro círculo. Animación: respira, parpadea cada ~4 s y da un saltito cada ~12 s, sin cambiar de tamaño ni tapar nada; con «Reducir movimiento», quieta. Respeta lo que hoy decide si Yala IA aparece en el «+» (Ajustes puede quitarlo, `chatFABVisible`) y el candado de Pro (`isChatLocked`, que lleva a la mejora). Aplica donde está el «+»: Panel, Estadísticas y Registros (`FABStackView`), y también Compartido si usa el mismo `BotonMas`, resolviéndolo desde `BotonMas` si se puede.
3. **Dentro de la hoja y el abanico del «+»:** la opción Yala IA, que hoy es un círculo dorado con la chispa genérica (`icono: "sparkles"`), lleva la Gota (parte A incluida en 6C). Conserva nombre, área táctil, identificadores y candado.
4. Pruebas en `YalaTests/Mascota/`: reglas de la pieza base (mascota apagada, texto de accesibilidad, ocultar montos) y de la Gota del «+» (visible solo si Yala IA está visible, quieta con Reducir movimiento).

## Referencia de diseño · REGLA DURA · MOBBIN EN DISEÑO
- Fuente aprobada: `docs/propuestas/2026-12-18-revision-profunda-mascota-fable-mobbin/` en `origin/2.4` (`index.html`, `img/` con las capturas reales y las maquetas recomendadas, `referencias/` con las de Mobbin) y su artifact https://claude.ai/artifact/Ny8CfDeVuojwVs8vH9Kt3c. Nota de cierre de esa revisión: `tickets/done/maquetas-revision-profunda-mascota-fable-mobbin.md`. Míralas antes de construir y reproduce lo aprobado, fiel a la app.
- Todo trabajo de diseño usa Mobbin: consulta el conector de Mobbin para validar los detalles visuales de esta pieza (tamaño, globo con cola, jerarquía, claro y oscuro). Referencias de partida: Duolingo · Duo a la izquierda con globo https://mobbin.com/screens/d191305b-ec16-4ecd-8e1a-41372f5bdea8 · Duolingo · «How are you learning math?» https://mobbin.com/screens/ce101753-63a5-4c96-bf23-33f584d0a4ba · Fable · Scout presentándose grande https://mobbin.com/screens/de7a0c24-1cb0-43fc-b261-c5d679640e68. No inventes referencias. Mobbin es referencia: manda el design system de Yala y la propuesta aprobada.
- La Gota es la de la app (`Yala/App/DesignSystem/Mascota/`), no un dibujo nuevo.

## Reglas vigentes de la mascota (siguen valiendo)
- Se llama «Yala IA». Interruptores de Ajustes de la mascota. Tope de 64 pt en pantallas de uso (56 cabe). Una sola Gota animada por pantalla (la del «+»). Con texto de accesibilidad la Gota se esconde y el texto se queda con el sitio. Con «Ocultar montos», ninguna cifra en lo que dice. Con la mascota apagada, cada pieza vuelve a lo de hoy, sin Gota ni globo. Para VoiceOver se lee «Yala IA: …» y la Gota es decoración.

## Qué NO hay que tocar
- Archivos fuera del `toca:` de esta pieza, salvo que sea imprescindible: si hace falta otro, anótalo en el cierre con el motivo. Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.
- El arreglo de YAL-619 (`gasto-compartido-repartido-vuelve-bandeja`) corre en paralelo: no toques `Yala/Services/Groups/GroupTransactionBridge.swift`, `GroupBridgeRaceCleaner.swift`, `GroupsPendingBridgeResume.swift`, `Yala/App/Logic/GroupDraftFinalizationLogic.swift`, `Yala/Services/DraftService.swift`, `Yala/App/ViewModels/InboxViewModel.swift` ni `Yala/App/AppBootstrapper.swift`, ni la lógica de borradores de gastos compartidos.
- Widgets, Live Activities, ficha de App Store, web, backends, esquemas de CloudKit y cualquier despliegue. No toques los `.ckdb` sin commitear de `~/Yala`. Datos reales de Jürgen: no.

## Pruebas y dispositivos
- Pruebas compilando una sola vez: pipeline serial (limpiar simuladores muertos, DerivedData de sesiones cerradas y cachés de XcodeBuildMCP de worktrees que ya no existen → compilar UNA vez con `xcodebuild build-for-testing -jobs 2` sin simulador encendido → encender 1 simulador → correr las pruebas filtradas con `test-without-building` → apagarlo). No solapes compilación, simulador y pruebas.
- Capturas de antes y después en el simulador (Yala Dev, Debug-Dev), en claro y oscuro, guardadas en `capturas/` del worktree y listadas en el resumen de cierre y en la card.
- Permiso explícito para usar un segundo simulador (tope: 2 simuladores en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (`python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador sin reintentar en bucle. Reglas de seguridad del iPhone 14 de QA: solo Debug-Dev y cuenta `test@yala-app.pe`, sin pedir ni buscar su contraseña; nunca instales encima de la Yala de TestFlight; nunca el iPhone personal de Jürgen; no modifiques datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar; nada en grupos reales; no cerrar sesión, no restaurar, no desinstalar ni actualizar TestFlight, no conectar ni desconectar integraciones reales, ningún pago real.

## Entrega y cierre
- Rama base `2.4`. Haz un único rebase sobre `origin/2.4` antes de abrir el PR. PR contra `2.4` en auto-merge apenas quede abierto, sin esperar CI ni otros PRs.
- Commits y PR sin firma de IA. En el cuerpo del PR: `Closes YAL-620`.
- Nota de cierre en `tickets/done/` con «Decidido sin consultar», «Saltado o asumido sin preguntar» y «Lección».
- Al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.
- Termina con `/cerrar-total`.


## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **¿Cómo sabe el «+» cuál opción es Yala IA?** Marca `BotonMasOpcion.esYalaIA`. La Gota sentada llama al mismo `elegir(id)` que la hoja: hereda candado de Pro, `chatFABVisible` y lo que haga cada pantalla. Compartido necesita esa marca en `GroupsContainerView.swift` (una línea fuera del `toca:`, anotada en el cierre).
2. **Varios globos:** una Gota por globo (maqueta 4A); solo la primera saluda.
3. **Mascota apagada o texto de accesibilidad:** tarjeta con el texto, sin Gota ni globo.
4. **Saludo:** saltito de 1,4 s desde que aparece; luego el reloj se apaga.
5. **Gota del «+»:** anima solo con su página visible y la app activa (`animaSoloVisible`); quieta con Reducir movimiento; candado pequeño si Yala IA es Pro; se aparta con el abanico abierto.
6. **Gota en hoja y abanico:** quieta (una sola animada por pantalla).
7. **Dónde vive el movimiento nuevo:** en `MascotaGota.swift`, porque la extensión de widgets compila ese fichero.
