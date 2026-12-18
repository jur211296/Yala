Yala
# Conciliador: estados de cuenta en tarjetas de crédito (doble moneda y cuotas) · Parte 2: pantallas
---
toca: Yala/App/Logic/Conciliador/ConciliadorLogica.swift, Yala/App/Logic/Conciliador/ConciliadorTexto.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorView.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorAjustesView.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorLecturaView.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorListoView.swift, Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift, Yala/Resources/*.lproj/ConciliadorTarjeta.strings, Yala/Utils/L10n+ConciliadorTarjeta.swift, YalaTests/Conciliador/ConciliadorLogicaTests.swift, YalaTests/ConciliadorTarjeta/, YalaUITests/ConciliadorTarjeta/, tickets/backlog/2026-12-17-conciliador-tarjetas-de-credito-pantallas.md, tickets/done/2026-12-17-conciliador-tarjetas-de-credito-pantallas.md
depende: Yala/conciliador-tarjetas-de-credito-motor
cierre: cierra-sola
esfuerzo: high
card: YAL-566
escrito: 2026-12-17
pruebas-ui: si
---

Fecha: 2026-12-17

Escrito: 2026-12-17 16:40 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Parte 2 de 2 (YAL-566). La parte 1 (`Yala/conciliador-tarjetas-de-credito-motor`, YAL-565) deja en 2.4 la lógica: ciclo de corte, resultado por línea (soles y dólares), cuotas ya registradas y la semilla de UITest. Esta parte la muestra y la enciende. Unas 2 h.

## Antes de empezar
- Lee `tickets/done/2026-12-17-conciliador-tarjetas-de-credito-motor.md` y el PR de la parte 1: ahí está la forma del resultado por línea y de las cuotas.
- La parte 1 está declarada en `depende:`. Si sus cambios no están en origin/2.4 al arrancar, no construyas sobre su rama: para con `BLOQUEANTE:` en «Necesita de ti».

## Contexto
Pedido de Jürgen del 17-dic, en el chat de Frank (decisiones t2454u y t2454s13480). En su BCP Crédito no sale «¿No cuadra con tu banco?»: pidió que el conciliador también funcione en tarjetas de crédito («si obvio»). Después decidió el alcance, con las opciones recomendadas:
1. **Ciclo de corte:** en una tarjeta con día de corte se concilia el ciclo de la tarjeta (del día siguiente al corte anterior hasta el día de corte), no el mes calendario. Sin día de corte, el mes calendario como hoy.
2. **Dos monedas (PEN + USD, como BCP Crédito):** el estado de cuenta se sube UNA sola vez y se concilian las dos monedas a la vez, separando las filas por moneda, cada una contra su línea de la tarjeta.
3. **Cuotas:** las cuotas del estado de cuenta que correspondan a compras en cuotas ya registradas en Yala salen **desmarcadas con el aviso «Ya registrada en cuotas»**, para no duplicar el gasto.
4. **Pagos y abonos** a la tarjeta se cruzan como cualquier movimiento.

## Por qué hoy no sale (origin/2.4)
- `ConciliadorLogica.ofreceConciliar` devuelve `!esCuentaDeSistema && !esTarjetaDeCredito && !archivada`. El comentario lo dice: «tarjetas de crédito, cuyo ciclo de facturación no es el mes (fuera del alcance de 2.4)». Viene del conciliador 2.4 (commit `be858cb290`, ticket `tickets/done/2026-12-07-maquetas-conciliador-2-4.md`, card YAL-51).
- Todo el flujo asume mes calendario (`ConciliadorLogica.mes / mesPorDefecto / mesesElegibles / fechaDelAjuste`), una sola moneda por cuenta (`ConciliadorMotor.comparar` manda a `otraMoneda` las filas en otra divisa, y `ConciliadorLogica.pantalla` abre «otra cuenta» si el documento trae otra moneda) y movimientos 1 a 1. `ConciliadorModelo.registrosDeYala` lee solo la cuenta abierta.

## Lo que ya existe y se reusa (solo leer)
- **Ciclo:** `Yala/App/Logic/CreditCardStatementLogic.swift` (`Cycle`: `statementDate`, `statementClosesAt` exclusivo, `nextStatementDate`; días 1…28) y `CreditCardStatementSummary.swift`. Los días de corte y de pago los guarda la principal de la tarjeta (`AccountCardLogic.ownsCardSettings`).
- **Dos monedas:** una tarjeta bimoneda es una principal más líneas en otra divisa (`accounts.lineRoles`, `AccountLineRole.line(principalID)`, `AccountLineLogic`). La hoja de la tarjeta ya cambia de línea con `selectedLineID` en `AccountDetailSheet`.
- **Cuotas:** una compra en cuotas se guarda UNA vez, por el total, en la fecha de compra (`TransactionItem.installmentCount`, `CreditCardReminderScheduler.installmentTerms(of:)`, `Yala/App/Logic/Cuotas24/` — `CompraEnCuotasService.compras`, `CuotasTarjetaLogic`, `CuotasCalculo`, `InteresCuotas`). Las cuotas no crean movimientos: el banco, en cambio, lista cada mes «CUOTA 02/06».
- **Lectura del PDF:** `Yala/App/Logic/Importar24/EstadoDeCuentaLector.swift` (moneda heredada entre páginas; cada movimiento trae su `currency`).

## Qué se pide
1. **Encender:** `ConciliadorLogica.ofreceConciliar` deja pasar las tarjetas de crédito (siguen fuera las de sistema y las archivadas). Actualiza su comentario y el caso de `ConciliadorLogicaTests`. La fila «¿No cuadra con tu banco?» sale en la hoja de la tarjeta igual que en una cuenta, en la misma posición; en una tarjeta bimoneda abre la conciliación de la tarjeta entera, no solo de la línea que se ve.
2. **Elegir el período** (`ConciliadorAjustesView`): en tarjeta con día de corte, el selector ofrece ciclos («21 nov – 20 dic»), por defecto el último cerrado; sin día de corte, meses como hoy. La lectura («Comparando con tus registros del 21 nov al 20 dic») y el cierre usan el mismo rótulo.
3. **Resultado con dos monedas** (`ConciliadorResultadoView`): una sola subida, las dos monedas a la vez. Propuesta recomendada: arriba un selector segmentado «Soles · Dólares» con el número de faltantes de cada una; la lista y la barra fija de abajo («Tu deuda terminaría en S/ X · El banco dice S/ Y», «Cuadra» / «A S/ Z») siguen a la moneda elegida; «Registrar los N» y «A la Bandeja» guardan lo marcado de las dos monedas (el botón dice el total). Una moneda sin diferencias muestra «Cuadra» en su segmento. Valida esta propuesta contra Mobbin antes de dibujar (ver abajo); si Mobbin muestra un patrón claramente mejor sin salir del molde del conciliador, úsalo y anótalo en «Decidido sin consultar». Una tarjeta de una sola moneda y una cuenta normal se ven exactamente como hoy.
4. **Cuotas ya registradas:** una sección propia, plegable, «Ya registradas en cuotas» bajo «Lo que falta», con cada fila desmarcada, la marca «Cuota 2 de 6 · <compra>» y el aviso «Ya registrada en cuotas: marcarla duplicaría el gasto». Se puede marcar a mano (queda como un faltante más). No suma a la barra mientras está desmarcada.
5. **Cierre** (`ConciliadorListoView`): por moneda, «Tu ciclo del 21 nov al 20 dic cuadra con tu banco» o «Quedó a US$ Z del banco», con «Ajustar» por línea cuando aplica (la regla de hoy: solo si no cuadra y nada quedó en la Bandeja).
6. **Textos:** tabla nueva `ConciliadorTarjeta.strings` en los idiomas de `Yala/Resources/*.lproj` (los mismos que `GruposBuscarInvitar.strings`), con su `L10n+ConciliadorTarjeta.swift`; español neutro en es y es-419. Las cifras de deuda con el formato de la hoja de la tarjeta.
7. **Accesibilidad:** Dynamic Type hasta AX5 (el selector, la barra y los botones no tapan la lista), VoiceOver lee la moneda y el estado de la cuota, claro y oscuro, Liquid Glass.

## Diseño · REGLA DURA · MOBBIN EN DISEÑO
Antes de tocar las vistas, busca en Mobbin (MCP de Mobbin) referencias de: (a) conciliación o resumen de estado de cuenta con dos monedas o dos cuentas en una pantalla (selector segmentado frente a secciones apiladas, p. ej. apps bancarias y de finanzas personales como Revolut, Wise, Monzo, Nubank, Copilot), y (b) una fila desmarcada con aviso de «ya registrado / posible duplicado». Deja en el cierre 2–4 enlaces de las pantallas que usaste y qué tomaste de cada una. Mobbin es referencia: no se cambia el design system de Yala ni el molde actual del conciliador.

## Qué NO hay que tocar
- El motor y el modelo de la parte 1 (`ConciliadorMotor`, `ConciliadorModelo`, `ConciliadorTarjeta`) salvo arreglos puntuales anotados en el cierre y el PR.
- `CreditCardStatementLogic`, `Cuotas24/`, la hoja de la tarjeta fuera de la fila del conciliador, la hoja de cuentas normales, gateway y web.
- Pro: el mismo regalo y oferta del conciliador (una conciliación de tarjeta gasta el mismo regalo).
- `Localizable.strings`: los textos nuevos van en la tabla nueva.

## Cómo se sabe que está bien
- XCUITest en `YalaUITests/ConciliadorTarjeta/` con la semilla de la parte 1: la fila sale en la hoja de la tarjeta; se ve el ciclo; el resultado muestra soles y dólares con su barra; la cuota sale desmarcada con su aviso; «Registrar» guarda cada fila en su línea y volver a conciliar el mismo ciclo ya no las muestra; tarjeta archivada sin fila.
- Unit en `YalaTests/ConciliadorTarjeta/`: `ofreceConciliar` con tarjeta, rótulo del ciclo, textos que resuelven en todos los idiomas.
- Una cuenta normal se ve y concilia igual que hoy (los XCUITest de `YalaUITests/Conciliador/` siguen verdes).
- Capturas antes (la hoja de BCP Crédito sin la fila) y después (fila, ciclo, resultado en soles y en dólares, sección de cuotas, cierre) en claro, oscuro y AX5, en `capturas/` (`antes.png`, `despues.png` y las demás), listadas en el resumen.
- Si el iPhone 14 está libre, device-QA con un estado de cuenta inventado «PRUEBA-…» de una tarjeta bimoneda creada para la prueba y borrada al final.

## Entrega
- Al empezar, crea `tickets/backlog/2026-12-17-conciliador-tarjetas-de-credito-pantallas.md` (card YAL-566); al cerrar, pásalo a `tickets/done/2026-12-17-conciliador-tarjetas-de-credito-pantallas.md` con qué se hizo, capturas, enlaces de Mobbin y «Decidido sin consultar».
- PR a 2.4 en auto-merge, con `Part of YAL-566` en el cuerpo.

## Pruebas y dispositivos
- Pipeline serial de Yala en la Mini: limpiar (simuladores muertos, DerivedData de sesiones cerradas, cachés de XcodeBuildMCP de worktrees que ya no existen) → compilar UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, `-derivedDataPath` propio) sin simulador encendido → encender 1 simulador → correr cada prueba filtrada con `test-without-building -only-testing:…` → apagarlo. Recompila solo si cambia el código. Si `qa/scripts/pruebas-rapidas.sh` está en la base, es la forma normal. No solapes compilación, simulador y UITests.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (candado: `python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador y no reintentes en bucle. Reglas del iPhone 14 (cuenta real de Jürgen con TestFlight):
  - Solo Debug-Dev. Nunca instales un build Debug encima del Yala de TestFlight.
  - No toques datos reales ni modifiques los existentes. Los datos de prueba se llaman «PRUEBA-…» y se borran antes de cerrar (la lista de lo creado y borrado va en el cierre).
  - Nada en Compartido ni en grupos. No cierres sesión, no fuerces restaurar, no desinstales, reinstales ni actualices TestFlight. No conectes ni desconectes integraciones reales. Ningún pago real.
  - Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada o la más robusta y lo anotas en «Decidido sin consultar». No inventes diseño fuera de lo que dice este encargo y el molde actual del conciliador.
- Si algo de este encargo contradice la card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge apenas quede abierto con el CI en marcha; la sesión cierra sin esperar el CI ni el merge.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- Los índices (`qa/coverage/*.json`, `tickets/`, `docs/TICKETS.md`) se editan al final, tras rebasear.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.
- Termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · Tamaño** → un solo PR. Por qué: ~12 ficheros de código + 16 `.strings` + pruebas; cabe en las 2 h. Alternativa descartada: partir (las pantallas no tienen pieza estable suelta).

**D1 · La parte 1 no estaba en origin/2.4 al arrancar (PR abierto con auto-merge y CI en marcha)** → se compila en local encima de su rama y el PR solo se abre cuando la parte 1 esté en 2.4 (rebase deja fuera su commit). Si su CI sale rojo o no entra a tiempo, `checkpoint_nocturno.py preservar` con `BLOQUEANTE:`. Por qué: `depende:` declarado permite esperar la dependencia; el PR nunca lleva commits de la otra rama. Alternativa descartada: parar en el acto (la parte 1 estaba a ~1 h de entrar).

**D2 · Mobbin sin sesión en el Chrome de la Mini** → se sigue con la propuesta recomendada del encargo (selector segmentado arriba) y se dice en el cierre, sin enlaces. Por qué: regla de casa («si no hay sesión, dilo y sigue»). Alternativa descartada: inventar enlaces.

**D3 · Rótulos del ciclo** → `ConciliadorTexto` detecta si el período es un mes calendario (`ConciliadorLogica.mes(de: inicio) == período`) y, si no, usa el rango del ciclo («21 nov – 20 dic», `DateIntervalFormatter` con plantilla `dMMM`). Así el título, la lectura, «cuadra», «vacío» y «Listo» cambian solos, también en `ConciliadorEstadoView` sin tocarla. Alternativa descartada: pasar un flag «es ciclo» por todas las vistas (más ficheros, mismo resultado).

**D4 · Selector de moneda** → selector propio de cápsula (molde `GenericSegmentedPill`) con id por moneda; solo sale con más de una línea. Nombre de la moneda: `CurrencyCode.shortPluralName` capitalizado («Soles», «Dólares»); cada segmento dice los faltantes o «Cuadra». Por qué: el componente compartido no deja poner id por opción y está fuera del `toca`. La elección vive en un `@State` de la vista (perderla al rehacerse la hoja solo vuelve a la principal).

**D5 · Deuda en la barra** → en tarjeta de crédito con saldo negativo, «Tu deuda terminaría en S/ X» y «El banco dice S/ Y» en positivo (`PanelAccountCardLogic.amountKind/displayedValue`, el formato de la hoja). Con saldo a favor, el texto de siempre.

**D6 · Cuotas ya registradas** → sección plegable (cerrada al abrir) bajo lo que falta, con su marca y el aviso; marcar una suma al botón y a la barra (el modelo ya lo hace con `cuotasMarcadas`). «Marcar todos» no las toca (regla de la parte 1).

**D7 · «Listo» con dos monedas** → título «cuadra» si cuadran todas; si no, «Quedó diferencia con el banco»; debajo, una línea por moneda («Soles: cuadra con tu banco» / «Dólares: quedó a US$ Z del banco») y «Ajustar» por línea con la regla de hoy. Una sola línea: exactamente como hoy.

**D8 · `ofreceConciliar`** → se quita el parámetro `esTarjetaDeCredito` (ya no decide nada) y se actualizan sus dos llamadas de la hoja y la prueba. El período por defecto en la hoja sale de `ConciliadorTarjeta.periodoPorDefecto` con los días de la principal.

**D9 · Device-QA en el iPhone 14** → no se hace: sesión nocturna sin nadie y sin PDF de una tarjeta bimoneda real; el XCUITest con la semilla cubre el flujo. Queda como guion en el ticket.
