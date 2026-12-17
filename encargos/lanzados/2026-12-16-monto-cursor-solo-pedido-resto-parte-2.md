Yala
# Monto: que el cursor solo se mueva cuando se pide en otras diez pantallas con monto (grupos, pagos planificados y flujo de caja), parte 2 de 2
---
toca: Yala/App/Views/Groups/GroupExpenseFormView.swift, Yala/App/Views/Groups/GroupSplitEditorCard.swift, Yala/App/Views/Groups/SettlementFormView.swift, Yala/App/Views/Groups/SplitLines/GroupSplitLineSheet.swift, Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePagoPlanificadoView.swift, Yala/App/Views/Planning/BudgetEditorView.swift, Yala/App/Views/Planning/Components/ScheduledPaymentPaidSheet.swift, Yala/App/Views/Planning/ScheduledPaymentEditorView.swift, Yala/App/Views/Reports/CashFlow/CalculoMonto/FlujoCalculoMontoSheet.swift, Yala/App/Views/Reports/CashFlow/PagosDeLinea/FlujoPagosDeLineaCard.swift, YalaTests/BugsMontoEiPad/BugsMontoEiPadTests.swift, tickets/backlog/2026-12-16-monto-cursor-solo-pedido-resto-parte-2.md, tickets/done/2026-12-16-monto-cursor-solo-pedido-resto-parte-2.md
depende: Yala/monto-cursor-solo-pedido-resto-parte-1
cierre: cierra-sola
esfuerzo: medium
card: YAL-522
escrito: 2026-12-16
pruebas-ui: si
---

Escrito: 2026-12-16 18:07 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 16-dic a las 17:58 (Lima), en el chat: «Encola todo lo que tengas en 2.4 que pueda salir ya». Es la segunda mitad de las otras 20 pantallas con monto (la primera es YAL-517).

Cards:
- **YAL-522** (prioridad Media; creada para esta mitad): https://linear.app/yala-pe/issue/YAL-522
- YAL-517 es la primera mitad (ya cerrada por otra sesión).

Revisado el 16-dic contra los PR recientes de jur211296/Yala y contra tickets/done de origin/2.4: ninguna de estas diez pantallas está hecha.

## Antes de empezar: la base
Esta es la segunda mitad; la primera (`monto-cursor-solo-pedido-resto-parte-1`, card YAL-517) ya cerró antes de que arranques (la cola lo garantiza) y trae `SeleccionDelMontoSoloPedidaTests` con sus diez ficheros. Su PR queda en auto-merge y puede no estar aún en 2.4: no esperes a que se mergee.
- Haz `git fetch` y mira si `origin/2.4` ya trae las diez pantallas de la parte 1 en `.onlyWhenRequested`. Si las trae, parte de `origin/2.4`.
- Si no, parte de la rama de la parte 1 (busca su rama con `gh pr list -R jur211296/Yala --search "monto-cursor-solo-pedido-resto-parte-1"`), abre tu PR a 2.4 igualmente y dilo en el cuerpo del PR.

## Contexto
El lote del 16-dic (YAL-483) arregló en el ayudante común `AmountInputHelper.reformatKeepingCaret` la pérdida de teclas al poner la coma de miles, y en Nuevo registro y en las transferencias también la del cursor. Falta cerrar la del cursor en el resto de campos de monto. Con `selection: $cursor` a secas, SwiftUI reescribe el cursor en cada repintado; si la app está trabada, la tecla en cola entra a mitad y se pierde (medido con la pila en YAL-483: «1249.5» en dólares quedaba en «12,495» o «124.5»). El arreglo del texto ya lo heredan todos; falta este.

## Qué se pide
En cada uno de estos diez ficheros, los campos de monto que aún pasan la selección a secas:
- `Yala/App/Views/Groups/GroupExpenseFormView.swift`
- `Yala/App/Views/Groups/GroupSplitEditorCard.swift`
- `Yala/App/Views/Groups/SettlementFormView.swift`
- `Yala/App/Views/Groups/SplitLines/GroupSplitLineSheet.swift`
- `Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePagoPlanificadoView.swift`
- `Yala/App/Views/Planning/BudgetEditorView.swift`
- `Yala/App/Views/Planning/Components/ScheduledPaymentPaidSheet.swift`
- `Yala/App/Views/Planning/ScheduledPaymentEditorView.swift`
- `Yala/App/Views/Reports/CashFlow/CalculoMonto/FlujoCalculoMontoSheet.swift`
- `Yala/App/Views/Reports/CashFlow/PagosDeLinea/FlujoPagosDeLineaCard.swift`
Por campo: `selection: $miSeleccion.onlyWhenRequested` y quitar la línea que guarda `reformatted.selection` (el ayudante ya pone el cursor). Molde: `NewTransactionView` y `TransferAmountInputView` tal como quedaron en el lote. Añade cada fichero de esta mitad al test de cableado `SeleccionDelMontoSoloPedidaTests` (`YalaTests/BugsMontoEiPad/BugsMontoEiPadTests.swift` según la card; si el lote lo dejó en otro sitio, ahí, anotado). Regla: `.claude/rules/swiftui-ds.md`.
Si un fichero ya no tiene campos con la selección a secas en la base, no lo toques y dilo en el cierre. Si ves una pantalla de monto fuera de estas veinte con el mismo defecto, no la arregles: déjala en una card nueva en «lista para lanzar».

## Cómo se sabe que está bien
- Con el guion de `~/Claude/entregas/Yala--bugs-teclas-del-monto-y-ipad/medir-monto/` (app congelada 0,25 s a ratos, una tecla cada 0,15 s; si no está en esta máquina, está en la Max), «1249.5» queda en «1,249.5» 10 de 10 en un presupuesto, un gasto de grupo y un pago planificado.
- El test de cableado cubre los diez ficheros de esta mitad y `CursorDelMontoUITests` sigue en verde.
- Pruebas nuevas en verde y la suite completa una sola vez antes del PR.

## Qué NO hay que tocar
- El aspecto de los campos ni el teclado; `AmountInputHelper` salvo fallo medido (anótalo si lo tocas); el resto de cada pantalla.
- Los ficheros de la otra mitad (cuentas, favoritos, Bandeja, edición masiva, calculadora y tipo de cambio), la mascota y lo de iCloud.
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
- Al empezar, crea `tickets/backlog/2026-12-16-monto-cursor-solo-pedido-resto-parte-2.md` (card YAL-522). Al cerrar, pásalo a `tickets/done/2026-12-16-monto-cursor-solo-pedido-resto-parte-2.md` con su nota: qué se hizo, medición y «Decidido sin consultar».

## Cierre de la card en Linear (para que no se trabe)
YAL-522 queda en «Lista para lanzar» con su encargo completo. Al cerrar: `tablero cerrar YAL-522 …` (mira `tablero cerrar --help`). Si falla, no lo repitas: dilo en el cierre.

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

1. **Base.** `origin/2.4` no trae `.onlyWhenRequested` (ni la parte 1 ni el lote YAL-483 están mergeados) → parto de la rama de la parte 1 y el PR va a 2.4 diciéndolo. Sin rebase a 2.4 para no duplicar sus commits.
2. **Reparto por persona** (`GroupSplitEditorCard`): selección en diccionario con binding propio → `selectionBinding(for: id).onlyWhenRequested` y se quita el guardado de `reformatted.selection`; el «cursor al final» al tomar el foco queda como selección pedida.
3. **Test de cableado:** los regex se amplían para reconocer el binding del reparto, sin aflojar los de `$cursor`.
4. **Regla `swiftui-ds.md`:** se corrige la línea que daba estas pantallas por abiertas (ampliación puntual fuera del `toca`).
5. **Medición:** solo «después» en presupuesto, gasto de grupo y pago; el «antes» no distingue en simulador (parte 1 midió 10/10 también antes).
6. **Fuera de las veinte:** búsqueda hecha, ningún otro campo con la selección a secas → sin card nueva.
