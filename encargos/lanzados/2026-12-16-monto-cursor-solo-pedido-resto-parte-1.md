Yala
# Monto: que el cursor solo se mueva cuando se pide en otras diez pantallas con monto (cuentas, favoritos, Bandeja, edición masiva, calculadora y tipo de cambio), parte 1 de 2
---
toca: Yala/App/Views/Accounts/AccountFormView.swift, Yala/App/Views/Accounts/AccountLineBalanceEditor.swift, Yala/App/Views/Accounts/AsistenteCuenta/AsistenteCuentaView.swift, Yala/App/Views/Favorites/AsistenteFavorito/AsistenteFavoritoView.swift, Yala/App/Views/Favorites/FavoriteEditorView.swift, Yala/App/Views/Inbox/InboxDraftEditSheet.swift, Yala/App/Views/Records/BulkEditSheet.swift, Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift, Yala/App/Views/Shared/SplitCalculatorSheet.swift, Yala/App/Views/Transactions/Components/ExchangeRateCapsule.swift, YalaTests/BugsMontoEiPad/BugsMontoEiPadTests.swift, tickets/backlog/2026-12-16-monto-cursor-solo-pedido-resto-parte-1.md, tickets/done/2026-12-16-monto-cursor-solo-pedido-resto-parte-1.md
depende: Yala/bugs-teclas-del-monto-y-ipad
cierre: cierra-sola
esfuerzo: medium
card: YAL-517
escrito: 2026-12-16
pruebas-ui: si
---

Escrito: 2026-12-16 18:07 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 16-dic a las 17:58 (Lima), en el chat: «Encola todo lo que tengas en 2.4 que pueda salir ya». Son las otras 20 pantallas con monto de YAL-517, partidas en dos encargos de diez para no pasar de unos 15 archivos.

Cards:
- **YAL-517** (principal, prioridad Media): https://linear.app/yala-pe/issue/YAL-517
- YAL-522 es la segunda mitad de este mismo trabajo (otro encargo, que arranca después de este).

Revisado el 16-dic contra los PR recientes de jur211296/Yala y contra tickets/done de origin/2.4: ninguna de estas diez pantallas está hecha.

## Antes de empezar: la base
Esta card arranca cuando el PR del lote «Bugs de 2.4: teclas perdidas en el monto, iPad…» (rama `encargo/2026-12-16-bugs-teclas-del-monto-y-ipad`, card YAL-483) esté en 2.4. Ese PR queda en auto-merge, pero espera el CI y hoy lo frena un rojo ajeno de 2.4 (la prueba de deshacer una importación, que otra sesión arregla). No esperes a que se mergee.
- Haz `git fetch` y mira si `origin/2.4` ya trae `AmountInputHelper` con el arreglo del lote y el test `SeleccionDelMontoSoloPedidaTests` (búscalo con `git grep`; el ayudante y el molde son NewTransactionView y TransferAmountInputView). Si los trae, parte de `origin/2.4` como siempre.
- Si no los trae, parte de la rama del lote (`origin/encargo/2026-12-16-bugs-teclas-del-monto-y-ipad`), abre tu PR a 2.4 igualmente y dilo en el cuerpo del PR. Si esa rama tampoco existe, no construyas sobre nada inventado: cierra sin cambios explicándolo y deja la card en «lista para lanzar».

## Contexto
El lote del 16-dic (YAL-483) arregló en el ayudante común `AmountInputHelper.reformatKeepingCaret` la pérdida de teclas al poner la coma de miles, y en Nuevo registro y en las transferencias también la del cursor. Falta cerrar la del cursor en el resto de campos de monto. Con `selection: $cursor` a secas, SwiftUI reescribe el cursor en cada repintado; si la app está trabada, la tecla en cola entra a mitad y se pierde (medido con la pila en YAL-483: «1249.5» en dólares quedaba en «12,495» o «124.5»). El arreglo del texto ya lo heredan todos; falta este.

## Qué se pide
En cada uno de estos diez ficheros, los campos de monto que aún pasan la selección a secas:
- `Yala/App/Views/Accounts/AccountFormView.swift`
- `Yala/App/Views/Accounts/AccountLineBalanceEditor.swift`
- `Yala/App/Views/Accounts/AsistenteCuenta/AsistenteCuentaView.swift`
- `Yala/App/Views/Favorites/AsistenteFavorito/AsistenteFavoritoView.swift`
- `Yala/App/Views/Favorites/FavoriteEditorView.swift`
- `Yala/App/Views/Inbox/InboxDraftEditSheet.swift`
- `Yala/App/Views/Records/BulkEditSheet.swift`
- `Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift`
- `Yala/App/Views/Shared/SplitCalculatorSheet.swift`
- `Yala/App/Views/Transactions/Components/ExchangeRateCapsule.swift`
Por campo: `selection: $miSeleccion.onlyWhenRequested` y quitar la línea que guarda `reformatted.selection` (el ayudante ya pone el cursor). Molde: `NewTransactionView` y `TransferAmountInputView` tal como quedaron en el lote. Añade cada fichero de esta mitad al test de cableado `SeleccionDelMontoSoloPedidaTests` (`YalaTests/BugsMontoEiPad/BugsMontoEiPadTests.swift` según la card; si el lote lo dejó en otro sitio, ahí, anotado). Regla: `.claude/rules/swiftui-ds.md`.
Si un fichero ya no tiene campos con la selección a secas en la base, no lo toques y dilo en el cierre. Si ves una pantalla de monto fuera de estas veinte con el mismo defecto, no la arregles: déjala en una card nueva en «lista para lanzar».

## Cómo se sabe que está bien
- Con el guion de `~/Claude/entregas/Yala--bugs-teclas-del-monto-y-ipad/medir-monto/` (app congelada 0,25 s a ratos, una tecla cada 0,15 s; si no está en esta máquina, está en la Max), «1249.5» queda en «1,249.5» 10 de 10 en una cuenta (saldo inicial), la edición de un borrador de la Bandeja y la calculadora de partes.
- El test de cableado cubre los diez ficheros de esta mitad y `CursorDelMontoUITests` sigue en verde.
- Pruebas nuevas en verde y la suite completa una sola vez antes del PR.

## Qué NO hay que tocar
- El aspecto de los campos ni el teclado; `AmountInputHelper` salvo fallo medido (anótalo si lo tocas); el resto de cada pantalla.
- Los ficheros de la otra mitad (grupos, planificación y flujo de caja), la mascota y lo de iCloud.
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
- Artifact visual de Claude (nunca Markdown ni PDF como entregable) con el antes y el después de la medición (10 de 10) en las pantallas medidas, y la lista de los diez ficheros con lo que se cambió en cada uno. El cierre lo enlaza. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-16-monto-cursor-solo-pedido-resto-parte-1.md` (card YAL-517). Al cerrar, pásalo a `tickets/done/2026-12-16-monto-cursor-solo-pedido-resto-parte-1.md` con su nota: qué se hizo, medición y «Decidido sin consultar».

## Cierre de la card en Linear (para que no se trabe)
YAL-517 queda en «Lista para lanzar» con su encargo completo. Al cerrar: `tablero cerrar YAL-517 …` (mira `tablero cerrar --help`). Si falla, no lo repitas: dilo en el cierre.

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
## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **Base.** `origin/2.4` (c53e5eea4) no trae `SeleccionDelMontoSoloPedidaTests` ni el molde → se parte de `origin/encargo/2026-12-16-bugs-teclas-del-monto-y-ipad` (PR #1519, en auto-merge). El PR va a 2.4 igual y lo dice.
2. **Los diez ficheros siguen con la selección a secas en la base** (medido con `git grep`): se tocan los diez, ninguno se salta.
3. **Calculadora de partes:** solo el total es monto; las partes llevan `.constant(nil)` y no se tocan.
4. **`AmountInputHelper` no se toca:** ningún fallo medido lo pide.
5. **Test de cableado:** el mismo `SeleccionDelMontoSoloPedidaTests`, parametrizado por fichero con el número de campos; además exige cero `selection: $x` a secas en un `TextField` y cero `reforma….selection` guardados.
6. **Medición:** «antes» = la rama del lote compilada en un worktree temporal; «después» = esta rama. Las tres pantallas del encargo.
7. **Regla `.claude/rules/swiftui-ds.md`:** una línea fuera del `toca:` para que deje de decir que todos los demás llamadores siguen abiertos.
8. **Pantallas fuera de las veinte:** ninguna con el defecto (`git grep`), así que no hace falta card nueva.
