Yala
# Cierre privado colgado en «Quitando tus datos…»: medir sin XCUITest si se cuelga de verdad y arreglar la prueba o la causa (continuación de YAL-53)
---
toca: Yala/Services/CloudSync/CloudSessionSignOut.swift, Yala/App/Logic/PrivateSignOutExportGateLogic.swift, YalaUITests/Flows/SessionExitsPerCellUITests.swift, qa/cuarentena.json, tickets/backlog/private-cell-c-sign-out-uitests-hang-on-the-progress-screen.md, tickets/done/private-cell-c-sign-out-uitests-hang-on-the-progress-screen.md
cierre: cierra-sola
esfuerzo: high
card: YAL-488
escrito: 2026-12-16
pruebas-ui: si
---

Escrito: 2026-12-16 18:07 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 16-dic a las 17:58 (Lima), en el chat: «Encola todo lo que tengas en 2.4 que pueda salir ya». Es la continuación que dejó escrita la sesión `bugs-cierre-privado-y-vuelta-icloud-migrada` (texto original en `~/Claude/entregas/Yala--bugs-cierre-privado-y-vuelta-icloud-migrada/continuacion.md`).

Cards:
- **YAL-488** (principal, prioridad Media): https://linear.app/yala-pe/issue/YAL-488 · lee su contexto con `tablero ver YAL-488`.
- YAL-53 es la card original; no la muevas.

Revisado el 16-dic contra los PR recientes de jur211296/Yala y contra tickets/done de origin/2.4: sigue sin hacerse.

## Antes de empezar: la base
Esta continuación necesita lo que dejó el PR 1513 (rama `encargo/2026-12-16-bugs-cierre-privado-y-vuelta-icloud-migrada`): las dos pruebas de la celda C en `qa/cuarentena.json` hasta el 2026-12-30 y la sección «Medido el 2026-12-16» del ticket. Ese PR está en auto-merge, pero espera el CI y hoy un rojo ajeno de 2.4 (la prueba de deshacer una importación, que otra sesión arregla) lo frena.
- Haz `git fetch` y mira si `origin/2.4` ya trae esas entradas en `qa/cuarentena.json` y esa sección del ticket. Si las trae, parte de `origin/2.4` como siempre.
- Si no las trae (PR 1513 sin mergear), parte de la rama de ese PR (`origin/encargo/2026-12-16-bugs-cierre-privado-y-vuelta-icloud-migrada`), abre tu PR a 2.4 igualmente y dilo en el cuerpo del PR. Nunca esperes a que ese PR se mergee. Al final, rebasea sobre `origin/2.4` si ya entró.

## Contexto
Dos XCUITest del cierre de la sesión privada con la sesión de la nube que sobrevive se quedan girando en «Quitando tus datos de este dispositivo…» y nunca enseñan el aviso de que la sesión sigue abierta:
- `SessionExitsPerCellUITests.test_privateCell_C_signOutWithASurvivingSession_stopsAndSaysSo`
- `SessionExitsPerCellUITests.test_privateCell_C_signOutAfterAFailedMigrationWithNothingPending_isNoLongerStoppedByIt`
Están en cuarentena hasta el 2026-12-30 (dueño frank). Lo medido el 16-dic está en el ticket `tickets/backlog/private-cell-c-sign-out-uitests-hang-on-the-progress-screen.md`, sección «Medido el 2026-12-16». En corto: el log de la app se corta en `CloudSignOut started path=private` y no sale el `NSLog` de `PrivateSignOutExportGate: vueltas=…`; durante la espera, XCTest hizo unas 88.000 lecturas del árbol de accesibilidad. Hipótesis sin aislar: el bucle de la prueba (`exportPending.exists` más `survived.waitForExistence`) ahoga el hilo principal donde corre la espera del export.

## Qué se pide
1. Medir SIN XCUITest: lanzar Yala Dev en el simulador con `-uitest -uitest-reset -uitest-skip-onboarding -uitest-seed minimal -uitest-sign-out-keeps-session`, llegar a «Cerrar sesión» conduciendo con XcodeBuildMCP (`snapshot_ui` y `tap elementRef`; axe no entrega toques en esta máquina) y mirar en el log si sale `PrivateSignOutExportGate: vueltas=` antes de 60 s.
2. Si sale: el problema es de la prueba. Espacia las consultas del bucle o espera primero a que desaparezca `signout_progress_screen`; las dos pruebas pasan 3 de 3 y salen de la cuarentena.
3. Si no sale: pon rastro en cada paso entre `signOutStarted` y `finalizeSessionExit` y bisecta con eso; arregla la causa para que la persona llegue siempre al aviso (si en un teléfono real también se queda delante de una pantalla que no termina, es un bug de producto).

## Cómo se sabe que está bien
- Las dos pruebas pasan 3 de 3 en el simulador y salen de `qa/cuarentena.json`, o la causa queda medida (con o sin XCUITest) y escrita en el ticket.
- El ticket pasa a `tickets/done/` si se arregla; si no, se queda en backlog con lo medido.
- Pruebas nuevas en verde y la suite completa una sola vez antes del PR.

## Qué NO hay que tocar
- La vuelta a iCloud (YAL-26, ya hecha) ni `Yala/App/Views/Settings/StorageSettingsView.swift`.
- Esquema de iCloud y de Supabase; producción. El iPhone 14 solo si hace falta y con las reglas de siempre; el cierre de sesión real de Jürgen nunca.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (va solo a Development; un despliegue a producción solo lo hace Dan con autorización). Nada de producción, App Store Connect, gateway, web ni Supabase. Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros: fuera del toca, solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, no el genérico, y `-derivedDataPath` propio) sin simulador encendido. Después enciende el simulador, corre cada prueba filtrada con `test-without-building -only-testing:…` y apágalo. Recompila solo si cambia el código. Si `qa/scripts/pruebas-rapidas.sh` está en la base, es la forma normal. La suite completa, una sola vez antes del PR.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador y no reintentes en bucle. Reglas del iPhone 14 (cuenta real de Jürgen con TestFlight):
  - Nunca instales un build Debug encima del Yala de TestFlight: solo Debug-Dev.
  - No toques datos reales ni modifiques los existentes. Los datos de prueba se llaman «PRUEBA-…» y se borran antes de cerrar (la lista de lo creado y borrado va en el cierre).
  - Nada en Compartido ni en grupos. No cierres sesión, no fuerces restaurar, no desinstales, reinstales ni actualices TestFlight. No conectes ni desconectes integraciones reales. Ningún pago real.
  - Nunca uses el iPhone 18 Pro Max personal de Jürgen.
  - Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Las contraseñas y los códigos nunca van a un chat ni a un archivo.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Entrega
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con lo medido: el log de la corrida sin XCUITest (sale o no sale el `vueltas=` y en cuántos segundos), la causa, el arreglo y el 3 de 3 de las dos pruebas, con capturas reales de la pantalla de progreso y del aviso. El cierre lo enlaza.

## Cierre de la card en Linear (para que no se trabe)
YAL-488 queda en «Lista para lanzar» con su encargo completo. Al cerrar: `tablero cerrar YAL-488 …` (mira `tablero cerrar --help`). Si falla, no lo repitas: dilo en el cierre.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o la más robusta y lo anotas. Ninguna sesión inventa diseño: lo que no esté decidido queda como propuesta en el artifact y en «Decidido sin consultar».
- Lo que pueda gastar dinero (API de pago, créditos de uso, servicios con cobro) NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti».
- Si algo de este encargo contradice una card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre. Si algo ya no pasa o ya está hecho en origin/2.4, no lo toques y dilo en el cierre con la evidencia.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, `Part of` con cada card.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`qa/coverage/*.json`, `tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total.
---

## Paso 0

- **Base:** el PR 1513 seguía abierto al arrancar (16-dic, 18:45), así que la rama parte de `origin/2.4` más un merge de la suya.
- **Cómo se conduce el simulador:** esta sesión no trae XcodeBuildMCP; se usa Device MCP, que toca por el árbol de accesibilidad.
- **Orden:** primero la medición sin XCUITest; según salga o no el `vueltas=`, se toca la prueba o el producto. Nunca los dos a ciegas.
- **Ficheros previstos:** `SessionExitsPerCellUITests.swift` y `qa/cuarentena.json` si es la prueba; `CloudSessionSignOut.swift` o `PrivateSignOutExportGateLogic.swift` si es el producto; el ticket en los dos casos.
