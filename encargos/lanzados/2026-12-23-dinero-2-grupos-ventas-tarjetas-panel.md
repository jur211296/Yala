Yala
# Dinero 2/2: cifras de grupos, ventas, tarjetas y el Panel que pueden salir mal
---
card: YAL-730
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-ui: no
toca: Yala/App/ViewModels/GroupStatsViewModel.swift, Yala/App/Logic/GroupBridgeStatsAdjustment.swift, Yala/App/Logic/Prestamos/PrestamosEnEstadisticas.swift, Yala/App/Logic/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasLogic.swift, Yala/App/Logic/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasService.swift, Yala/Services/InitialBalanceService.swift, Yala/App/Logic/Helpers/BalanceHelper.swift, Yala/App/Logic/Eficiencia8CalculadorasYCargaPanel/CargaPanelPorTramos.swift, YalaTests/DineroGruposVentasTarjetas/, tickets/done/dinero-2-grupos-ventas-tarjetas-panel.md
---

Escrito: 2026-12-23. Jürgen autorizó encolarlo ese día («Si»).

## Contexto

El 22-dic-2026 se ordenaron los hallazgos de cierres sin revisar (card YAL-702). El lote 1, «Dinero que puede salir mal», tiene 8 hallazgos vigentes en `docs/auditorias/2026-12-22-hallazgos-sin-revisar/` (`README.md` y `clasificacion.csv`). Se reparte en dos sesiones que pueden correr en paralelo; esta es la 2/2. El texto original de cada hallazgo está en la bandeja de Frank en la Max (`~/Claude/flota/hallazgos/frank.jsonl`, por id). Los archivos de `toca:` son el punto de partida probable; si el arreglo cae en otro archivo, hazlo ahí y dilo en el cierre.

## Qué hay que hacer

Para cada caso: confírmalo primero en `origin/2.4` con una prueba que falle o con una medición; si ya está resuelto o no se reproduce, no lo toques y dilo en el cierre con la evidencia.

1. **h-625d65b8d5 · Estadísticas de grupo con repartos repetidos.** «Las estadísticas de grupo tampoco quitan los repartos repetidos. Un segundo «Quitar» vacía el registro de lo conservado. Los repartos que cambian de id al editarse siguen sin cubrir.» Tu parte no debe contar doble.
2. **h-dbbe68af62 · Lectura fallida en Estadísticas.** «Si falla la lectura de ventas, Estadísticas cuenta como ingreso los cobros de «Me están devolviendo». Préstamos tiene lo mismo.» Si la lectura falla, esos cobros no deben pasar a ingresos; deja rastro del fallo.
3. **h-fc902d094e · Tarjeta creada a mitad de ciclo.** «Un saldo inicial fechado después del último corte (tarjeta creada a mitad de ciclo) se lee entero como «gastado desde el corte»; el banco ya lo facturó. Pasa con y sin cuotas; viene de cómo se fecha el saldo inicial.»
4. **h-7082d8abb1 · Dos teléfonos se pisan partes del saldo inicial.** «Dos teléfonos que pasan partes del mismo saldo inicial antes de sincronizar se pisan su importe (gana el último) y la suma deja de cuadrar.» Si arreglarlo pide cambiar el modelo de datos o la sincronización, no lo hagas: deja una propuesta corta en el cierre.
5. **h-e1bcbbfa00 · Conversión del Panel al abrir.** «En un arranque del simulador el saldo del Panel salió 104.929,72 en vez de 100.203,55 (los dólares convertidos a 3,72 en vez de 3,55) hasta navegar; no se reprodujo en tres intentos.» Intenta reproducirlo; si encuentras la causa, arréglala; si no, deja lo medido.
6. Pruebas nuevas en la subcarpeta propia `YalaTests/DineroGruposVentasTarjetas/`.
7. Deja la nota del trabajo en `tickets/done/dinero-2-grupos-ventas-tarjetas-panel.md`.

## Qué NO hay que tocar

- Las devoluciones (editar una devolución, signo en Estadísticas, «Me están devolviendo» en el flujo de caja y widgets): van en la sesión 1/2 del lote, card aparte. No toques `NewTransactionViewModel.swift`, `VentasEnFlujo.swift` ni `webapp/`.
- El modelo de datos y la sincronización, salvo lo mínimo y sin migraciones nuevas.
- `gateway/`, `Web/`, `marketing/`.
- Nada de datos reales ni cuentas reales en pruebas.

## Cómo se sabe que está bien

Cada uno de los cinco casos queda resuelto con su prueba, o explicado con evidencia si ya estaba resuelto, no se reproduce o pide una decisión. Las estadísticas de grupo no cuentan doble los repartos repetidos; un fallo de lectura no convierte cobros en ingresos; el saldo inicial de una tarjeta creada a mitad de ciclo no se lee como gastado desde el corte; las partes del saldo inicial no se pisan entre teléfonos (o queda la propuesta). Pruebas nuevas en verde y PR a `2.4` en auto-merge.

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

- **Repartos repetidos:** se cuentan una vez por `id` en la única entrada de Estadísticas. Los que cambian de id al editarse no: `SplitShare` no lleva marca de tiempo y Balances los suma a propósito; quitarlos solo aquí haría que las dos pantallas se contradigan. Propuesta en el cierre.
- **Segundo «Quitar»:** retira del registro solo lo que esa pasada borró, si el registro es de la misma cuenta. De otra cuenta, se vacía como hoy.
- **Lectura fallida:** valen los últimos préstamos y ventas leídos; sin memoria, los cobros enlazados no cuentan como ingreso. Siempre queda rastro.
- **Saldo inicial posterior al corte:** decisión B de Frank (Jürgen no la ha visto). Con el pago de ese corte abierto al crear la tarjeta, el saldo ya estaba facturado; con el pago pasado, sigue como gastado desde el corte.
- **`createdAt` y no la fecha del saldo:** la fecha del saldo es siempre el día 1 del mes, así que una tarjeta creada el 8 diría «Venció». Editar el importe conserva el `createdAt`.
- **Dos teléfonos y partes del saldo:** pide modelo o sincronización. Se mide y se propone; no se implementa.
- **Panel al abrir:** el conversor recibe el almacén antes de la primera espera del arranque.
