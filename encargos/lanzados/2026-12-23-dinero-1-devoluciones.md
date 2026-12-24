Yala
# Dinero 1/2: editar una devolución ya no la guarda como gasto, y otros casos de devoluciones
---
card: YAL-729
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-ui: no
toca: Yala/App/ViewModels/NewTransactionViewModel.swift, Yala/App/Views/Transactions/NewTransactionView.swift, webapp/src/worker/escrituraMovimientos.ts, webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/estadisticas/Distribucion.tsx, Yala/App/Logic/VentasEnCuotas24/VentasEnFlujo.swift, Yala/App/Logic/Calculators/ProjectedFlowBuilder.swift, YalaTests/DineroDevoluciones/, webapp/test/dinero-devoluciones/, tickets/done/dinero-1-devoluciones.md
---

Escrito: 2026-12-23. Jürgen autorizó encolarlo ese día («Si»).

## Contexto

El 22-dic-2026 se ordenaron los hallazgos de cierres sin revisar (card YAL-702). El lote 1, «Dinero que puede salir mal», tiene 8 hallazgos vigentes en `docs/auditorias/2026-12-22-hallazgos-sin-revisar/` (`README.md` y `clasificacion.csv`). Se reparte en dos sesiones que pueden correr en paralelo; esta es la 1/2, con las devoluciones. El texto original de cada hallazgo está en la bandeja de Frank en la Max (`~/Claude/flota/hallazgos/frank.jsonl`, por id).

Regla de la casa (`.claude/rules/ingreso-gasto.md`): un total de ingresos o de gastos acumula con signo; una devolución en una categoría de gasto resta de su lado. Un lado puede salir negativo y se enseña tal cual.

## Qué hay que hacer

Para cada caso: confírmalo primero en `origin/2.4` con una prueba que falle; si ya está resuelto, no lo toques y dilo en el cierre con la evidencia.

1. **h-bcc302d4d8 · Editar una devolución la guarda como gasto** (app y web). «Editar una devolución la convierte en gasto. La app hace lo mismo.» En la app, al guardar, `saveNormalTransaction` calcula `finalAmount = transactionType.isNegative ? -amount : amount` (`Yala/App/ViewModels/NewTransactionViewModel.swift`), así que una devolución (gasto con importe positivo) abierta como gasto se guarda negativa. Al abrir, el tipo ya se decide con `TransactionClassificationLogic.isIncome(tx)` (`NewTransactionView.swift`). En la web, `webapp/src/worker/escrituraMovimientos.ts` pone `amount = d.tipo === "gasto" ? -d.importe : d.importe` al editar, y la hoja de `webapp/src/client/app/Apuntar.tsx` manda el tipo. Arregla los dos lados para que editar una devolución conserve su signo, sin cambiar cómo se guardan gastos e ingresos normales.
2. **h-db2283c367 · Categoría con más devoluciones que gastos.** «Si en una categoría se devolvió más de lo que se gastó, la app del iPhone enseña la cifra sin signo y los porcentajes pueden pasar de 100. En la web sale en negativo.» Deja la app como la web y como la regla (con signo), y que los porcentajes no pasen de lo que corresponde. Si el arreglo de la app cae fuera de los archivos de `toca:`, hazlo donde corresponda y dilo en el cierre.
3. **h-0f229bc4c7 · «Me están devolviendo» proyectado como ingreso.** «Por lectura, sin medir: el Flujo de caja (`VentasEnFlujo.ocurrencias`) proyecta las cuotas de «Me están devolviendo» como ingreso; el saldo cuadra. La foto de los widgets de inicio lee `ProjectedFlowBuilder.Result.flows` y recibe esa devolución como ingreso del día.» Mídelo; si se confirma, que esas cuotas no cuenten como ingreso proyectado, sin cambiar el saldo.
4. Pruebas nuevas: en `YalaTests/DineroDevoluciones/` para la app y en `webapp/test/dinero-devoluciones/` para la web.
5. Si tocas `webapp/`, anota en el cierre que tras el merge el despliegue de la web pasa automáticamente a Dan. La sesión no despliega.
6. Deja la nota del trabajo en `tickets/done/dinero-1-devoluciones.md`.

## Qué NO hay que tocar

- Los otros cinco casos del lote (estadísticas de grupo, lectura de préstamos o ventas en Estadísticas, saldo inicial de tarjeta, dos teléfonos y el Panel): van en la sesión 2/2 del lote, card aparte.
- `Web/` (la web vieja), `gateway/`, `marketing/`.
- El modelo de compras en cuotas y de ventas, salvo lo mínimo.
- Nada de datos reales ni cuentas reales en pruebas.

## Cómo se sabe que está bien

Editar una devolución en la app y en la web la deja como devolución, con su signo; una categoría con más devoluciones que gastos se enseña con signo y con porcentajes coherentes en la app y en la web; las cuotas de «Me están devolviendo» no aparecen como ingreso proyectado en el flujo de caja ni en los widgets, y el saldo sigue cuadrando. Pruebas nuevas en verde (cada caso con su prueba que antes fallaba) y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Gate después del CI del PR anterior: justo antes del gate, mirar si el PR anterior sigue en CI. Si sigue, esperar a que entre y rebasar una sola vez, con el simulador apagado. Si `2.4` no se movió, seguir de frente. Si ese CI falla, no esperar: rebasar con lo que haya y seguir.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si cambias `webapp/`, corre también sus pruebas y su `typecheck`.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **¿Qué es una devolución al editar?** Un importe contrario a su categoría. Sin categoría manda el signo: nunca lo es. Se conserva solo si el tipo elegido sigue siendo el de antes; si cambia, se guarda como siempre.
- **¿Dónde se arregla la web?** En el Worker, que pone el signo. La hoja sigue mandando el importe en positivo.
- **¿Categoría a favor: fuera o en negativo?** En negativo, con 0 %, y en el mismo orden que la web (por tamaño). La web ya lo hacía: no se toca su pantalla.
- **¿Dónde va el arreglo de la app?** En las dos calculadoras, no en Distribución: así Panel, detalle y análisis de cuenta dicen lo mismo. Cae fuera de `toca:`, como permite el encargo. El núcleo compartido con el conector sigue la misma regla.
- **¿Las cuotas de «Me están devolviendo» desaparecen del Flujo de caja?** Salen de Ingresos y pasan a la partida de saldo, donde ya cae la cuota cobrada. El cierre no cambia.
- **¿Y los widgets?** La foto lleva aparte lo que solo mueve el saldo. Con el mismo cambio, devolver un préstamo deja de proyectarse como gasto en el widget de Gasto.
