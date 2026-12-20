Yala
# Mascota 3/4: las salidas de IA y los datos destacados los dice la Gota, y el chat se presenta grande y firma con cara y nombre
---
escrito: 2026-12-19
cierre: cierra-sola
esfuerzo: medium
card: YAL-622
release: no
depende: Yala/mascota-pieza-2-vuelven-los-interrogantes
toca: Yala/App/Views/Statistics/Components/InsightCard.swift, Yala/App/Views/Shared/AIInsightCardComponents.swift, Yala/App/Views/Statistics/InsightsTabView.swift, Yala/App/Views/Planning/PresupuestosIA/SugerenciaPresupuestoTarjeta.swift, Yala/App/Views/Inbox/BandejaIAAviso/BandejaIAAvisoView.swift, Yala/App/Views/Chat/ChatMessageBubble.swift, Yala/App/Views/Chat/ChatGreetingBubble.swift, Yala/App/Views/Chat/Inicio/ChatInicioGreeting.swift, Yala/App/Views/Chat/ChatSheetView.swift, Yala/App/DesignSystem/Mascota/GotaQueHabla.swift, Yala/Utils/L10n+MascotaChat.swift, Yala/Resources/*.lproj/MascotaChat.strings, YalaTests/MascotaChat/, tickets/done/mascota-pieza-3-ia-datos-y-chat.md
---

Escrito: 2026-12-19, hora de Lima. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en `origin/2.4`.

Pieza 3 de 4 de la implementación de la revisión profunda de la mascota (card de la revisión [YAL-618](https://linear.app/yala-pe/issue/YAL-618/revisar-a-fondo-la-presencia-de-la-mascota-con-fable-y-mobbin), PR #1602, mergeado en 2.4). Jürgen aprobó las siete opciones recomendadas («todo lo recomendado está bien») y autorizó encolar la implementación (t2483u, «Encola ambos»). Card de esta pieza: [YAL-622](https://linear.app/yala-pe/issue/YAL-622). Unas 2 h. Depende de `Yala/mascota-pieza-2-vuelven-los-interrogantes` (y de la pieza base de la pieza 1, `GotaQueHabla.swift`). La siguiente es `mascota-pieza-4-habla-en-cada-pestana`.

## Contexto
Hoy la IA se firma con la chispa genérica (`sparkles`) en muchos sitios, y en Estadísticas un resumen de IA lleva la Gota de 20 pt y otro la chispa. En el chat, cada respuesta lleva una cara de 28 pt sin nombre ni presentación.

Opciones aprobadas:
- **4A.** Las salidas de IA y los datos destacados los dice la Gota de 56 pt.
- **5C.** En el chat se presenta grande al abrir y después firma cada respuesta con cara y nombre.

## Qué se pide
1. **4A · Salidas de IA y datos destacados:** cada resumen, observación o sugerencia de IA sale del globo de la Gota de 56 pt a la izquierda (pieza base). Si hay dos seguidos, son dos globos de la misma Gota, como en un chat. Alcance de esta pieza:
   - Estadísticas: «Resumen con IA» (`InsightCard`, hoy Gota de ≈20 pt), las observaciones de IA y «Junta los nombres parecidos con Yala IA» (`InsightsTabView`), y las tarjetas comunes de IA (`AIInsightCardComponents`), hoy con chispa;
   - sugerencias de presupuesto con IA (`SugerenciaPresupuestoTarjeta`);
   - aviso de IA de la Bandeja (`BandejaIAAvisoView`).
   «Para decidir hoy» y la presencia general por pestaña son de la pieza 4: no los rehagas aquí. No cambies botones de acción con chispa que no sean salidas de IA ni datos destacados; si dudas, déjalo y anótalo.
2. **5C · Chat de Yala IA:** al abrir el chat vacío, la Gota grande (96 pt) se presenta («Hola, soy Yala IA. Puedo ayudarte con esto:», como Fable, Speak o Brainly) sobre las opciones de inicio. Después, cada respuesta lleva a su izquierda la cara de 40 pt y encima el nombre «Yala IA» (como Scout en Fable). Solo en el chat de Yala IA, no en el chat de Grupos ni en la vista previa de la bienvenida. El «?» que ya tiene el chat se queda.
3. Con la mascota apagada, lo de hoy. Textos nuevos, si hacen falta, en la tabla `MascotaChat` en los 16 idiomas.
4. Pruebas en `YalaTests/MascotaChat/`.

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
- No toques `Yala/App/Views/Inbox/InboxView.swift`.

## Pruebas y dispositivos
- Pruebas compilando una sola vez: pipeline serial (limpiar simuladores muertos, DerivedData de sesiones cerradas y cachés de XcodeBuildMCP de worktrees que ya no existen → compilar UNA vez con `xcodebuild build-for-testing -jobs 2` sin simulador encendido → encender 1 simulador → correr las pruebas filtradas con `test-without-building` → apagarlo). No solapes compilación, simulador y pruebas.
- Capturas de antes y después en el simulador (Yala Dev, Debug-Dev), en claro y oscuro, guardadas en `capturas/` del worktree y listadas en el resumen de cierre y en la card.
- Permiso explícito para usar un segundo simulador (tope: 2 simuladores en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (`python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador sin reintentar en bucle. Reglas de seguridad del iPhone 14 de QA: solo Debug-Dev y cuenta `test@yala-app.pe`, sin pedir ni buscar su contraseña; nunca instales encima de la Yala de TestFlight; nunca el iPhone personal de Jürgen; no modifiques datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar; nada en grupos reales; no cerrar sesión, no restaurar, no desinstalar ni actualizar TestFlight, no conectar ni desconectar integraciones reales, ningún pago real.

## Entrega y cierre
- Rama base `2.4`. Haz un único rebase sobre `origin/2.4` antes de abrir el PR. PR contra `2.4` en auto-merge apenas quede abierto, sin esperar CI ni otros PRs.
- Commits y PR sin firma de IA. En el cuerpo del PR: `Closes YAL-622`.
- Nota de cierre en `tickets/done/` con «Decidido sin consultar», «Saltado o asumido sin preguntar» y «Lección».
- Al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.
- Termina con `/cerrar-total`.



## Paso 0 — decisiones (resueltas en semi, sin consultar: menores y reversibles)

1. **Pieza base:** `GotaQueHabla` gana un tipo de parte `.rico` (texto de IA con su formato markdown) e identificadores opcionales en el globo y en sus botones, para que los ids de siempre (`presupuestosIA_usar`, `inbox_ai_notice_activate`…) sigan en los botones y las pruebas no cambien.
2. **Sitio de cada Gota:** Estadísticas y la sugerencia de presupuesto preguntan al interruptor `presupuestosHitos`; el aviso de la Bandeja y el chat, al de `ia`. Con el interruptor apagado se pinta la vista de antes, sin tocarla.
3. **Dos observaciones seguidas** son dos globos de UNA Gota (`GotaQueHabla(globos:)`), y solo la primera saluda.
4. **Gastos hormiga con IA:** lo que juntó la IA y su consejo van en globos; las filas de cada tienda siguen debajo como filas, porque son botones que abren registros. El titular pasa a la voz de la Gota («Junté los nombres de una misma tienda.»): «Yala IA juntó…» bajo el nombre «Yala IA» se repetía. La oferta sin permiso la dice la Gota con «Juntarlas».
5. **Aviso de IA de la Bandeja:** la X pasa a «Ahora no» como segundo botón del globo, con el mismo efecto (no vuelve en 30 días).
6. **Chat (5C):** la Gota de 96 pt solo con el avatar del chat encendido y sin texto de accesibilidad; con él, la presentación sale sin Gota grande. La cara del saludo sigue siendo la chica (28) como en la maqueta; las respuestas, 40 con el nombre encima. «Pensando…» hereda los 40 sin tocar su fichero.
7. **«Ocultar montos»:** las salidas de IA de Estadísticas no enmascaran cifras hoy (la regla solo rige en el Panel); se conserva igual.
8. **Capturas «antes»:** las reales del 18-dic de la propuesta de la revisión profunda (`docs/propuestas/2026-12-18-…/img/`), que muestran estas mismas pantallas sin la Gota.
