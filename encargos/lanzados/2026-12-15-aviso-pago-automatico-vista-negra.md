Yala
# Aviso del pago automático: la vista grande al mantenerlo presionado sale como un recuadro negro vacío
card: YAL-465
escrito: 2026-12-15
toca: YalaNotificacionAprobar/, YalaTests/NotificacionAprobarVista/, tickets/backlog/2026-12-15-aviso-pago-automatico-vista-negra.md, tickets/done/2026-12-15-aviso-pago-automatico-vista-negra.md
cierre: cierra-sola
esfuerzo: medium
pruebas-ui: no

Escrito el 15-dic 2026 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 (git log y los archivos del toca) antes de construir.

Jürgen autorizó encolarlo el 15-dic a las 07:56 (en chat, «Sí, encólalo al final de la cola»). Es un bug visible en TestFlight de una función de 2.4. Unas 1-2 h.

## Contexto
Jürgen lo reportó el 15-dic 07:52 con captura desde TestFlight: llega el aviso «Claro · S/ 114.80 listo para aprobar · Pago automático de hoy · BCP Crédito · Telefonía y comunicaciones». Al mantenerlo presionado, abajo aparecen bien los botones «Aprobar», «Recordar en 1 hora» y «Cambiar en Yala», pero la vista grande del aviso (donde debería verse el pago con su cuenta y categoría para elegirlas) sale como un recuadro negro/gris oscuro sin ningún contenido.

Esa vista es la Notification Content Extension YalaNotificacionAprobar (commit 7a12777487, «notificaciones 2.4 parte 2 — aprobar el pago automático desde el aviso, eligiendo cuenta y categoría»): NotificationViewController.swift (138 líneas), DSDeLaExtension.swift, Info.plist (categoría yala.avisos24.pagoListo, UNNotificationExtensionDefaultContentHidden = true, InitialContentSizeRatio 0.75, UserInteractionEnabled) y su entitlements. Como DefaultContentHidden está en true, si la vista propia no dibuja nada queda solo el recuadro vacío.

Causas posibles a revisar (no asumir ninguna): la vista no se arma o no se le da tamaño (preferredContentSize, constraints, hosting de SwiftUI); los datos que lee del userInfo o del App Group no llegan en TestFlight (claves distintas a las que manda Avisos24, App Group o entitlements distintos entre Debug-Dev y Release); el fondo y el texto en el mismo color en modo oscuro; un fallo/crash de la extensión al cargar (memoria, fuente o recurso que no se empaquetó en el target); la extensión no se embebe o se embebe con otra configuración en el build de TestFlight.

## Qué se pide
1. Encontrar la causa real y anotarla en el cierre con la evidencia (log, captura o prueba que la reproduce). Si se puede, reproducirla primero en simulador Debug-Dev con un aviso de prueba de la categoría yala.avisos24.pagoListo (simctl push con un payload ficticio igual al que arma Avisos24) en modo oscuro, como en la captura.
2. Arreglarla para que la vista grande muestre el pago (comercio, monto, cuenta, categoría y los controles para elegir cuenta y categoría que ya existen), en claro y oscuro y con texto grande, usando el DS de la extensión tal como está. No rediseñar: si algo de UI no está decidido, queda como propuesta en «Decidido sin consultar».
3. Si con los datos incompletos o ausentes la vista no puede armarse, que muestre al menos el texto del aviso (comercio, monto, cuenta) en vez de quedar vacía; nunca un recuadro vacío.
4. Los botones «Aprobar», «Recordar en 1 hora» y «Cambiar en Yala» no cambian.
5. Pruebas nuevas en YalaTests/NotificacionAprobarVista/: lectura del payload real (con todas las claves y con claves faltantes) y que el modelo de la vista siempre tenga contenido que mostrar. Si probar la extensión exige agregar el target a las pruebas o tocar Yala.xcodeproj/project.pbxproj, o si la causa está en quien manda el aviso (Yala/App/Logic/Avisos24/), haz el cambio puntual y anótalo en el cierre como ampliación del toca.

## Qué NO hay que tocar
- Datos reales de Jürgen. Nada en el esquema de iCloud de producción.
- El router de notificaciones y el toque del aviso (otro encargo en cola, bandeja-aviso-abre-bandeja-y-prefijo-pasarela, cambia NotificationService.swift, InboxView.swift y Avisos24PagoAutomatico.swift: no los edites salvo que la causa esté ahí, y en ese caso solo lo mínimo). Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR. No esperes el merge de ningún PR.
- Nada fuera del toca salvo ampliaciones puntuales anotadas en el cierre. Nunca declares ni toques Yala/, YalaTests/ ni tickets/ enteros.

## Cómo se sabe que está bien
- En simulador Debug-Dev (y, si está libre, en el iPhone 14 de QA con build Debug-Dev), al mantener presionado un aviso de prueba del pago automático se ve la vista con el pago, en claro y oscuro y con texto grande; con payload incompleto se ve al menos el texto. Pruebas nuevas en verde.
- Compilar UNA vez con xcodebuild -jobs 2 (simulador por su id, DerivedData propio) y correr cada prueba filtrada con test-without-building; la suite completa una sola vez antes del PR.

## Pruebas y dispositivos
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP, solo con Debug-Dev. Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14. Si el iPhone 14 está ocupado, sigue con simulador.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Nunca el iPhone personal de Jürgen. En el iPhone 14: no modificar datos existentes, datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar, nada en grupos reales, no cerrar sesión, no restaurar, no desinstalar ni actualizar TestFlight, no conectar ni desconectar integraciones reales, ningún pago real (los avisos de prueba son solo payloads ficticios).
- Al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el antes (recuadro vacío) y el después (vista con el pago) en claro y oscuro, capturas reales, y la causa explicada en lenguaje simple.
- Al empezar, crea tickets/backlog/2026-12-15-aviso-pago-automatico-vista-negra.md (card YAL-465, https://linear.app/yala-pe/issue/YAL-465); al cerrar, pásalo a tickets/done/ con su nota (causa, qué se hizo, capturas, «Decidido sin consultar»).

## Reglas de la sesión
- Nadie contesta preguntas. Ninguna sesión inventa diseño; lo menor y reversible lo decides con la opción más robusta y lo anotas.
- Si algo de este encargo contradice un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge de otro PR.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.


## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.
> D1-D3 estaban en el ticket antes del código; D4-D7 se escribieron aquí con el arreglo ya hecho.

**D1 · ¿Tamaño?** → Un solo PR. Por qué: una causa y menos de 10 archivos. Alternativa descartada: partirlo, sin nada que partir.

**D2 · ¿Por dónde se empieza?** → Reproducir con un aviso ficticio en el simulador y leer el informe del fallo. Por qué: el encargo pide no asumir la causa. Alternativa descartada: arreglar por lectura del código.

**D3 · ¿Qué sale sin datos completos?** → El título y el texto del aviso. Por qué: ya están traducidos y llevan comercio, monto y cuenta. Alternativa descartada: una vista parcial, que sería diseño nuevo.

**D4 · ¿Cómo se arregla la causa?** → Enlazar `UserNotificationsUI.framework` en el target (ampliación del toca: `project.pbxproj`). Por qué: es lo que falta en el binario. Alternativa descartada: forzar la carga desde código, que depende de no optimizarse fuera.

**D5 · ¿Dónde vive la regla «siempre hay algo que enseñar»?** → En `Avisos24Aprobar.swift`, que compilan la app y la extensión (ampliación del toca). Por qué: las pruebas no ven el target de la extensión. Alternativa descartada: añadir la extensión a las pruebas.

**D6 · ¿Se corrige el monto cortado por el teclado que asoma iOS?** → Sí, pidiendo que se vuelva a medir al ocultarse. Por qué: sin eso la vista «con el pago» sale sin el monto. Alternativa descartada: dejarlo para otra card.

**D7 · ¿iPhone 14 y pruebas de interfaz?** → Solo simulador y sin XCUITest. Por qué: el iPhone lo estaba usando otra app y el encargo dice `pruebas-ui: no`. Alternativa descartada: tomar el teléfono.
