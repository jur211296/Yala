Yala
# Bugs de 2.4: teclas perdidas en el monto, tutoriales que no abren en iPad, nueve hojas a media altura y «Buscar» mal leído en «Más»
---
toca: Yala/Utils/AmountInputHelper.swift, Yala/App/Views/Transactions/NewTransactionView.swift, Yala/App/Views/Profile/ProfileView.swift, Yala/App/Views/Settings/TutorialsListView.swift, YalaUITests/Flows/SettingsLote15UITests.swift, Yala/App/ContentView.swift, Yala/App/Views/Settings/Integraciones/IntegracionProblemasSheet.swift, Yala/App/Views/Settings/Integraciones/IntegracionesAyudaSheet.swift, Yala/App/Views/Chat/ComoPedir24/ComoPedir24Sheet.swift, Yala/App/Views/Groups/MemberPickerView.swift, Yala/App/Views/Compartido/PrestamosHojas.swift, Yala/App/Views/Tutoriales24/Tutorial24CorreoNoLlegaView.swift, Yala/App/Views/Onboarding/Importar24/Importar24Piezas.swift, Yala/App/Views/Onboarding/PrimerosPasos/PracticeRecordsCleanupSheet.swift, Yala/App/Views/Shared/BotonMas.swift, YalaTests/BugsMontoEiPad/, YalaUITests/BugsMontoEiPad/, tickets/backlog/2026-12-16-bugs-teclas-del-monto-y-ipad.md, tickets/done/2026-12-16-bugs-teclas-del-monto-y-ipad.md, tickets/backlog/2026-11-29-dos-borrados-rapidos-en-el-monto-dejan-uno-sin-efecto.md, tickets/done/2026-11-29-dos-borrados-rapidos-en-el-monto-dejan-uno-sin-efecto.md
cierre: cierra-sola
esfuerzo: high
card: YAL-483
escrito: 2026-12-16
pruebas-ui: si
---

Escrito el 16-dic 2026 a las 10:20 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 16-dic a las 10:17 (Lima), en el chat: lote con los dos bugs de prioridad Alta, más las nueve hojas de iPad a media altura y el «Buscar» que VoiceOver lee mal. Rama base: origin/2.4. PR a 2.4.

Cards (lee cada una con `tablero ver <id>` antes de empezar; su sección «Contexto» trae la medición y la evidencia):
- **YAL-483** (principal, prioridad Alta): https://linear.app/yala-pe/issue/YAL-483
- YAL-482 (Alta): https://linear.app/yala-pe/issue/YAL-482
- YAL-486 (Baja): https://linear.app/yala-pe/issue/YAL-486
- YAL-484 (Baja): https://linear.app/yala-pe/issue/YAL-484

Revisado el 16-dic contra los PR recientes de jur211296/Yala y contra tickets/done de origin/2.4: ninguna de las cuatro está hecha. El PR 1503 (Lote L27 · iPad) dejó listo el modificador común `.yalaSheetDetents` y fue el que encontró las nueve hojas de YAL-486.

## Contexto y qué se pide

### 1. YAL-483 · Teclas perdidas en el monto (la más importante)
Si la app se traba un momento mientras escribes el monto, se pierden teclas: «1249.5» queda en «12,495» o «1,245», sin aviso. Medido el 15-dic sobre 2.4 en iPhone 17 Pro con iOS 27.2: con una tecla cada 0,15 s y trabas de 0,25 s, falla 5 de cada 6 veces en otra moneda y 1 de cada 6 en soles. Sin trabas no falla. En el CI pasa solo porque el runner es lento: la prueba del monto en francos suizos cayó 4 de 7 veces.
Causa probable (leída, sin instrumentar): `reformatAmountKeepingCaret` (NewTransactionView.swift) filtra el texto en onChange y lo reescribe, y lo que se teclea entre medias se pierde contra esa reescritura. Todos los campos de monto pasan por `AmountInputHelper.reformatKeepingCaret` (unos 25 llamadores).
- Que el reformateo no pise lo que llega mientras tanto: aplicar solo el cambio sobre el texto vivo del campo, o poner los miles sin reescribir el texto que se está editando.
- El arreglo va **en el helper común** (`Yala/Utils/AmountInputHelper.swift`) para que lo hereden todos los llamadores sin tocarlos uno por uno. NewTransactionView es el único llamador en el toca. Si el arreglo exige cambiar los llamadores, cambia los del monto principal (NewTransactionView y, como ampliación anotada, TransferAmountInputView) y deja los demás en una card nueva en «lista para lanzar».
- Incluye los dos ⌫ seguidos del ticket `tickets/backlog/2026-11-29-dos-borrados-rapidos-en-el-monto-dejan-uno-sin-efecto.md`, que trae una propuesta. Al cerrar, pásalo a tickets/done.
- Guion de la medición: `~/Claude/entregas/Yala--lote-l26-pruebas-ui-estables/medir-monto/` (si no está en esta máquina, está en la Max; si no lo alcanzas, rehaz la medición con SIGSTOP/SIGCONT y axe como dice la card).

### 2. YAL-482 · En iPad, tocar un tutorial de «Aprende Yala» no abre nada
Ajustes › Tutoriales en iPad: la fila se marca y no pasa nada. En iPhone funciona. Causa: en ProfileView.swift la pila del detalle en iPad es `detailPath: [ProfileDestination]` y la de iPhone es `NavigationPath()`; TutorialsListView empuja un `Tutorial24`, que la primera no admite (SwiftUI lo avisa en el log).
- O detailPath pasa a NavigationPath, o el tutorial entra como ProfileDestination. Revisa doTutorialNow e isOpen, que leen `detailPath.first`.
- Quita el XCTExpectFailure de iPad en `SettingsLote15UITests.test_tutorial_closesWithDoItNow_andTheListMarksItDone`.

### 3. YAL-486 · En iPad, nueve hojas más se abren a media altura
Pasar a `.yalaSheetDetents(_:)` / `(_:selection:)` (ya existe en ViewModifiers.swift, no lo cambies) estas hojas que siguen con `.presentationDetents` parcial: IntegracionProblemasSheet, IntegracionesAyudaSheet, ComoPedir24Sheet, MemberPickerView (elegir miembro), PrestamosHojas, Tutorial24CorreoNoLlegaView («El correo no llega»), Importar24Piezas (las dos hojas parciales) y PracticeRecordsCleanupSheet (limpieza de Primeros pasos). Además, el `.height(250)` del botón «+» (BotonMas.swift) y la hoja DEBUG de semillas de Ajustes (ProfileView.swift, `.presentationDetents([.medium])`). En iPhone y en Split View estrecho, todo igual que hoy. Regla en `.claude/rules/swiftui-ds.md` («El tamaño de una hoja lo decide la VENTANA»).

### 4. YAL-484 · En iPad con la ventana estrecha, VoiceOver lee «Buscar» en «Más»
iPad Pro 13, con Registros abierto: al estrechar la ventana, la barra de abajo pinta «Más» en el quinto sitio, pero el árbol de accesibilidad da Button «Buscar» (id magnifyingglass) con la imagen de «Más» dentro. Las pestañas viven en ContentView.swift (`Tab(L10n.Tab.more…)` y `Tab(L10n.Tab.search…, role: .search)`). Prueba una etiqueta de accesibilidad explícita en «Más» y «Buscar», o darles identidad propia. **No cambies el orden de las pestañas ni su .id: cambiarlos en caliente cerraba la app.** Si la causa está en RootTabLayoutLogic, cambio puntual anotado.

## Cómo se sabe que está bien
- YAL-483: con la app congelada 0,25 s a ratos y una tecla cada 0,15 s, «1249.5» queda en «1,249.5» 10 de 10, en soles y en otra moneda; y dos ⌫ seguidos borran dos caracteres. Prueba unitaria del helper en YalaTests/BugsMontoEiPad/ que reproduzca la carrera.
- YAL-482: los 15 tutoriales abren en iPad y en iPhone, y SettingsLote15UITests.test_tutorial_closesWithDoItNow_andTheListMarksItDone pasa entera en iPad Pro 13 sin XCTExpectFailure.
- YAL-486: las nueve hojas, el «+» y la hoja de semillas se abren grandes en iPad Pro 13 a pantalla completa, e igual que hoy en iPhone y en Split View estrecho.
- YAL-484: tras estrechar con Registros abierto, el quinto botón dice «Más» en el árbol de accesibilidad (prueba de UI en YalaUITests/BugsMontoEiPad/ o comprobación con VoiceOver anotada).
- Pruebas nuevas en verde y la suite completa una vez antes del PR.

## Qué NO hay que tocar
- El aspecto del campo de monto ni el teclado. El diseño de la biblioteca de tutoriales ni su contenido. El orden de las pestañas ni su .id. El modificador `.yalaSheetDetents` en sí.
- La Bandeja (Yala/App/Views/Inbox/) y las piezas de la mascota: las tienen otras sesiones. Tampoco lo de iCloud y cierre de sesión (Yala/Services/CloudSync/, ReturnToICloudSheet): hay una sesión viva ahí.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros. Fuera del toca, solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (va solo a Development; un despliegue a producción solo lo hace Dan con autorización). Nada de producción, App Store Connect, gateway, web ni Supabase.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, no el genérico, y `-derivedDataPath` propio) sin simulador encendido. Después enciende el simulador, corre cada prueba filtrada con `test-without-building -only-testing:…` y apágalo. Recompila solo si cambia el código. Si `qa/scripts/pruebas-rapidas.sh` está en la base, es la forma normal. La suite completa, una sola vez antes del PR.
- Simulador de iPad Pro 13 y uno de iPhone 17 Pro sobre la misma compilación.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador y no reintentes en bucle. Reglas del iPhone 14 (cuenta real de Jürgen con TestFlight):
  - Nunca instales un build Debug encima del Yala de TestFlight: solo Debug-Dev.
  - No toques datos reales ni modifiques los existentes. Los datos de prueba se llaman «PRUEBA-…» y se borran antes de cerrar (la lista de lo creado y borrado va en el cierre).
  - Nada en Compartido ni en grupos. No cierres sesión, no fuerces restaurar, no desinstales, reinstales ni actualices TestFlight. No conectes ni desconectes integraciones reales. Ningún pago real.
  - Nunca uses el iPhone 18 Pro Max personal de Jürgen.
  - Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Las contraseñas y los códigos nunca van a un chat ni a un archivo.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el antes y el después de las cuatro cards: la medición del monto (antes y después, 10 de 10), capturas reales del tutorial abierto en iPad, de las hojas grandes en iPad y de control en iPhone, y el árbol de accesibilidad de «Más». El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-16-bugs-teclas-del-monto-y-ipad.md` (cards YAL-483, YAL-482, YAL-486, YAL-484). Al cerrar, pásalo a `tickets/done/2026-12-16-bugs-teclas-del-monto-y-ipad.md` con su nota: qué se hizo, capturas y «Decidido sin consultar».
- En el cuerpo del PR, `Part of` con cada card que cierre.

## Cierre de las cards en Linear (para que no se traben)
Antes de cerrar cada card en Linear, completa su sección Encargo, porque en el camino a Done pasa por «Lista para lanzar» y Linear la rechaza si el encargo está incompleto (YAL-486 lo tiene vacío). Por cada card:
```
tablero mover <ID> --a lista --sin-encolar --encargo-que "…" --encargo-ok "…" --encargo-no-tocar "…" --agente frank
tablero cerrar <ID> …
```
Usa el texto de este encargo para las tres secciones. Si `tablero cerrar` falla, no lo repitas: dilo en el cierre.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción más robusta y lo anotas. Ninguna sesión inventa diseño: lo que no esté decidido queda como propuesta en el artifact y en «Decidido sin consultar».
- Si algo de este encargo contradice una card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre. Si una de las cuatro ya no pasa en origin/2.4, no la toques y dilo en el cierre con la evidencia.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial (YAL-483 primero) y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total.
