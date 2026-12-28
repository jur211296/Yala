Yala
# Mes desde tu día de cobro en Presupuestos, avisos de Estadísticas e Informes
---
card: YAL-27
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/ciclo-dia-de-pago-base-y-menu
toca: Yala/App/ViewModels/BudgetsViewModel.swift, Yala/App/Views/Planning/BudgetsListView.swift, Yala/App/Views/Planning/Components/BudgetPeriodSelectorSheet.swift, Yala/App/Logic/Helpers/BudgetPeriodInterval.swift, Yala/App/Logic/BudgetRemainingLogic.swift, Yala/App/Logic/ResumenOpcionB/ResumenOpcionBLogic.swift, Yala/App/Logic/Calculators/InsightsCalculator.swift, Yala/App/Views/Statistics/InsightsTabView.swift, Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift, Yala/App/ViewModels/FinancialReportViewModel.swift, Yala/App/Views/Reports/FinancialReportView.swift, Yala/App/Logic/CicloDeCobro/, YalaTests/CicloDeCobroResto/, tickets/done/2026-12-27-ciclo-dia-de-pago-presupuestos-avisos-informes.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Depende de `Yala/ciclo-dia-de-pago-base-y-menu`. Si su PR todavía está abierto y necesitas su código, parte de su rama `encargo/2026-12-27-ciclo-dia-de-pago-base-y-menu` y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge.

Jürgen eligió la opción A para el ciclo del mes según el día de pago (YAL-27, t2581u-4): una opción más en el menú de período. Y dejó dos inquietudes: «Lo del nombre me da preocupación que no entiendan que es “Mi mes”, nada lo explica. Y que pasa si tengo más de una TC con diferentes fechas de corte?»
- Propuesta: `tickets/done/maquetas-ciclo-dia-de-pago.md` (PR #1722). Artifact: https://claude.ai/artifact/MmZa3NG5kUPYsN5btE22CW. La maqueta (parche y capturas) está en la Mini, en `~/Claude/entregas/Yala--maquetas-ciclo-dia-de-pago/`. Si corres en la otra máquina, léela por `ssh mini` o cópiala a tu carpeta temporal. Es solo referencia: no subas el parche de la maqueta.
- En A, la primera vez que se toca la opción Yala pregunta «¿Qué día te pagan?»; después se cambia en el mismo menú. En el Panel se lee el nombre y, debajo, las fechas. «Este mes» no cambia.
- **Tarjetas de crédito:** este ciclo es un solo día elegido por la persona, el día en que le pagan. Cada tarjeta de crédito ya tiene su propio `creditCardStatementDay` («Día de corte») y `creditCardPaymentDay` («Día de pago») en `Yala/Models/Account.swift`, y su estado de cuenta lo calcula `CreditCardStatementLogic`. Son independientes: el ciclo nuevo no lee ni cambia los días de ninguna tarjeta.

Segunda pieza. Lee primero `tickets/done/2026-12-27-ciclo-dia-de-pago-base-y-menu.md`. La maqueta dejó pendiente que los avisos de Estadísticas siguen diciendo «cierra el 31 dic» con el ciclo elegido, y que con letra grande las fechas del título de Presupuestos se parten en dos líneas.

## Qué se pide

1. Presupuestos tiene la misma opción en su menú de período. Con el ciclo elegido, los presupuestos mensuales cuentan y muestran el rango del ciclo, y su cabecera enseña las fechas. Con letra grande, el título se lee bien.
2. Los avisos de Estadísticas hablan del mismo ciclo elegido (por ejemplo, la fecha en que cierra el período).
3. Informes usa el ciclo cuando está elegido, con el mismo nombre y las mismas fechas.
4. Usa el mismo nombre y subtítulo que dejó la primera pieza.
5. Pruebas en `YalaTests/CicloDeCobroResto/`. Capturas en SE y grande, claro, oscuro y letra grande.
6. Nota en `tickets/done/2026-12-27-ciclo-dia-de-pago-presupuestos-avisos-informes.md`.

## Diseño

- **Mobbin (regla de Jürgen del 17-dic):** antes de construir la interfaz, busca en Mobbin cómo resuelven otras apps este mismo patrón y cita de 2 a 4 referencias concretas (app y qué tomas de cada una) en el artifact de cierre.
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas).
- Textos nuevos en español neutro latinoamericano y en los 16 idiomas, en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.

## Qué NO hay que tocar

- No cambies el comportamiento con el mes calendario.
- No cambies los días de corte y pago de las tarjetas ni el flujo de caja.
- Los widgets de iOS quedan fuera de esta pieza.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Con día 25, Presupuestos, los avisos de Estadísticas e Informes usan del 25 al 24 cuando el ciclo está elegido.
- Pruebas de `YalaTests/CicloDeCobroResto/` y `YalaTests/CicloDeCobro/` en verde.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. No esperes el CI ni el merge de ningún otro PR. Justo antes de abrir tu PR, `git fetch` y un solo rebase sobre `origin/2.4`, y build/simulador una vez después.
- Confirma primero que cada punto sigue vigente en `origin/2.4`; si alguno ya está resuelto, no lo rehagas y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (ni Co-Authored-By de IA); el hook la rechaza.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- **Simuladores:** tienes permiso explícito para usar un segundo simulador si lo necesitas (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado: si está ocupado, sigue con otra cosa o con un simulador. En el iPhone 14 solo Debug-Dev con `test@yala-app.pe`; nunca datos reales, producción ni el iPhone personal de Jürgen. Apaga y limpia los simuladores que enciendas.
- Al lanzar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. El cierre lo enlaza.

## Cierre

Modo `cierra-sola`: con el trabajo completo, termina con `/cerrar-total`, deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Si en modo nocturno surge algo vital, preserva el trabajo con checkpoint recuperable y deja la card en «Espera decisión», sin dar por completo lo incompleto. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones antes de escribir

1. **Base:** la rama de la primera pieza (PR #1736, abierto). Un solo rebase sobre `origin/2.4` antes del PR.
2. **Presupuestos:** «Mi mes» es una opción más del menú de tipo, bajo «Mensual». Enseña los mismos presupuestos mensuales
   con el rango del ciclo. Se recuerda en el teléfono, para no elegirlo en cada arranque.
3. **La cabecera dice las fechas** («25 nov – 24 dic»), porque la píldora ya dice «Mi mes». En una línea también con letra
   grande.
4. **Avisos de Estadísticas:** con «Mi mes» puesto, los presupuestos mensuales van por el ciclo. Tocar un aviso abre
   Presupuestos en el mismo mes del que habla el aviso.
5. **Límite por regla** («según lo que ganas»): se queda en el mes en que te pagan, que es donde empieza el ciclo.
6. **Predicción de cierre** («a este ritmo»): su curva va por día del mes de calendario. Con «Mi mes» se calla.
7. **Alertas de presupuesto, tarjeta del Panel, nota de salud, Yala IA y widgets:** siguen por mes de calendario. Abrir
   una alerta pone Presupuestos en «Mensual», para que las cifras sean las de la alerta.
8. **Informes:** el mismo menú y las fechas bajo la píldora, como en el Panel. El Flujo de caja no cambia.
9. **Fuera del `toca:`**, lo mínimo: detalle y gráficas de presupuesto, la fila, la rueda de período y la cabecera ‹ ›.
   Sin eso, la lista diría un mes y el detalle otro.
