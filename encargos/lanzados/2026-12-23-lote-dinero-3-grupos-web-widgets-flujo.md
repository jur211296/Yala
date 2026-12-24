Yala
# Lote de dinero 3: repartos de grupo editados sin conexión, estado de cuenta de tarjeta en la web, signo en widgets y dos casos del Flujo de caja
---
card: YAL-740
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
toca: Yala/App/Logic/GroupSplitLinesBridgeLogic.swift, webapp/src/client/app/CuentaDetalle.tsx, Yala/App/Logic/Helpers/WidgetInsightsLogic.swift, YalaWidgets/Services/WidgetDataService.swift, Yala/App/Logic/FlujoMotorMes/FlujoPartidaDeSaldo.swift, Yala/App/Views/Reports/CashFlow/DetalleMes/FlujoPartidaMotivoTexto.swift, Yala/App/Logic/VentasEnCuotas24/VentasEnFlujo.swift, Yala/Resources/es.lproj/LoteDinero3.strings, YalaTests/LoteDinero3/, tickets/backlog/widgets-de-inicio-categoria-con-mas-devoluciones-sin-signo.md, tickets/backlog/flujo-de-caja-partida-nombra-grupos-lo-que-te-devuelven-de-una-venta.md, tickets/backlog/flujo-de-caja-venta-en-cuotas-en-cuenta-que-no-suma.md, tickets/done/lote-dinero-3-grupos-web-widgets-flujo.md
---

Escrito: 2026-12-23. Jürgen dio el OK ese día en su 1:1 (t2562u: «Lanza lo de hallazgos también y encola lo que quieras después o antes de TestFlight»; «Lo importante es tener un TestFlight con todo dentro al final»). Este lote va **antes del barrido final de 2.4 y del cierre con TestFlight**.

## Contexto

Cinco hallazgos de los cierres de los dos lotes de dinero del 23-dic: devoluciones (PR #1684) y grupos, ventas, tarjetas y Panel (PR #1685). Los detalles de cada uno están en la bandeja de hallazgos de Frank (`~/Claude/flota/hallazgos/frank.jsonl` en la Max) y en los tickets citados.

## Qué hay que hacer

1. **Gasto de grupo editado sin conexión por dos personas** (`h-c747882f18`): si dos personas editan el mismo gasto de grupo sin conexión, quedan los dos repartos y se suman, en Balances y en Estadísticas. Se vio en el código, no reproducido: reprodúcelo primero con una prueba. Propuesta del hallazgo: reutilizar el reparto de cada persona al editar. Arregla la causa para que quede un solo reparto vigente por persona y gasto.
2. **Estado de cuenta de tarjeta en la web** (`h-616f3d3d34`): la web calcula el estado de cuenta de una tarjeta creada a mitad de ciclo con la regla anterior, así que no coincide con la app. Lleva a la web la regla que usa hoy la app (probablemente `webapp/src/client/app/CuentaDetalle.tsx`; confírmalo) y agrega una prueba en la web.
3. **Widgets de inicio sin signo** (`h-dd6d90318c`, `tickets/backlog/widgets-de-inicio-categoria-con-mas-devoluciones-sin-signo.md`): las categorías de los widgets de inicio siguen sin signo cuando te devolvieron más de lo que gastaste (`WidgetInsightsLogic.netExpenseSlices`). El widget debe dar las mismas cifras que Estadísticas, con el centro, «Otros» y los porcentajes cuadrando.
4. **Flujo de caja, nombre de la devolución de una venta** (`h-24c8e6d50d`, `tickets/backlog/flujo-de-caja-partida-nombra-grupos-lo-que-te-devuelven-de-una-venta.md`): lo que te devuelven de una venta aparece como «Parte de gastos de grupo que no es tuya». Dale su propio nombre en la partida, en los 16 idiomas, cobrado o por cobrar.
5. **Flujo de caja, venta en cuenta que no suma** (`h-07ae332829`, `tickets/backlog/flujo-de-caja-venta-en-cuotas-en-cuenta-que-no-suma.md`): una venta que cuenta como ingreso y se cobra en una cuenta que no suma sube el cierre previsto del mes (`VentasEnFlujo.ocurrencias` no mira la cuenta). El cierre del mes y «Al 30 tendrías» deben dar la misma cifra.
6. Textos nuevos en una tabla propia `LoteDinero3.strings` en los 16 idiomas (solo `es` va en `toca:`). Pruebas nuevas en `YalaTests/LoteDinero3/`, una por hallazgo. Si arreglas un ticket del backlog, muévelo a `tickets/done/`. Nota del trabajo en `tickets/done/lote-dinero-3-grupos-web-widgets-flujo.md`.

## Qué NO hay que tocar

- El saldo inicial de tarjeta pasado a cuotas desde dos teléfonos sin conexión (`h-0311306c60`): va en su propia sesión después de TestFlight.
- El modelo de lectura de estados de cuenta (`gpt-6-luna` en razonamiento bajo), `gateway/` y el esquema de iCloud.
- No despliegues la web: el cambio de la web entra por PR.

## Cómo se sabe que está bien

Cada uno de los cinco casos da la cifra o el nombre correctos, igual en la app, los widgets y la web; pruebas nuevas en verde, y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **¿Sigue vigente?** Los cinco casos, sí. El 1 se reprodujo con una prueba: 47 fallos con el código de antes.
- **¿Qué reparto queda si dos personas editan a la vez?** El de la última edición, entero. Un teléfono que solo cambió el concepto no pisa el reparto del otro.
- **¿Basta con reutilizar la fila?** No: el servidor resuelve fila a fila y mezclaba partes de las dos ediciones. Al cambiar un reparto suben todos y el importe. Está en `GroupsSyncClient.swift`, fuera de `toca:`, porque la causa está ahí, como el arreglo de `GroupExpenseService.swift`.
- **¿Y si se edita desde la web o con una versión anterior?** Fuera: `gateway/` no se toca. Queda en un ticket.
- **¿Qué regla sigue la web para la tarjeta?** La del PR #1685, aún sin entrar en `2.4`: es la que pide el hallazgo. El cálculo está en `lecturas/tarjeta.ts`, no en `CuentaDetalle.tsx`, que no cambia.
- **Widget con una categoría a favor:** en negativo y con 0 %, en el orden de Estadísticas (por tamaño). El centro es el gasto del período. «Otros» lleva lo que falta para 100.
- **Nombre de la partida:** «Lo que te devuelven de una venta». La cuota cobrada y la que falta van juntas.
- **Venta en una cuenta que no suma:** sale también de Entradas, como ya pasa con cualquier pago planificado de esa cuenta.
