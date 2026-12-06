Yala
# Flujo de caja: el mes que no cuadra (ajustes de saldo, línea libre y fijo apagado)
---
toca: Yala/App/Logic/Calculators/CashFlowCalculator.swift, Yala/App/Logic/Calculators/CashFlowProjectionCalculator.swift, Yala/App/Logic/Calculators/ProjectedFlowBuilder.swift, Yala/App/Logic/FlujoMotorMes/, Yala/App/Logic/FlujoProyeccionInteligente/, YalaTests/FlujoMesQueNoCuadra/, qa/coverage/cash-flow-plan.json, qa/coverage/cashflow-waterfall-chart.json, tickets/backlog/2026-12-06-flujo-mes-que-no-cuadra.md, tickets/done/2026-12-06-flujo-mes-que-no-cuadra.md
esfuerzo: high
cierre: cierra-sola
card: tablero-flujo-de-caja-el-mes-que-no-cuadra-ajust-0cpj
---

OK de Jürgen (6-dic): encolar lo recomendado; la rama `2.4` se borró ese mismo día y lo que iba a 2.4 va a `2.3.1`.

## Contexto
La sesión «Tirones 2.3.1 · 8» (PR https://github.com/jur211296/Yala/pull/1352) dejó cuatro hallazgos al medir Flujo de caja con la semilla realista:
1. Con la semilla realista, el mes en curso sale con «Ajustes de saldo» de S/ -649.83: el saldo de hoy no es el del inicio de mes más lo entrado menos lo salido. Hay que mirar si son movimientos sin cuenta o de grupos, o algo del motor.
2. Con ajustes de saldo o transferencias en un mes, «empezaste + entró − salió» no cuadra con el cierre.
3. Una línea libre (sin categoría) sigue absorbiendo lo que les falta a los gastos fijos de los meses que vienen (se dejó así por conservador).
4. Un gasto fijo apagado puede volver si pasa de detectarse por grupo a detectarse por comercio (su clave cambia).
El motor del mes vive en `Yala/App/Logic/FlujoMotorMes/` y los calculadores de `Yala/App/Logic/Calculators/` (`CashFlowCalculator`, `CashFlowProjectionCalculator`, `ProjectedFlowBuilder`); la detección de fijos, en `FlujoProyeccionInteligente/` y `CashFlowProjectionCalculator`.

## Qué se pide
Un PR y un cierre para los cuatro.
1. Crea el ticket.
2. Por cada hallazgo: reprodúcelo con un test unitario y datos de prueba (la semilla realista o una mínima), encuentra la causa y arréglala en la lógica.
   - 1 y 2: el mes tiene que cuadrar. Si la diferencia es legítima (ajustes de saldo, transferencias, movimientos sin cuenta o de grupos), la lógica la expone como su propia partida con nombre para que «empezaste + entró − salió ± esa partida = cierre» siempre se cumpla. No cambies textos ni pantallas: cómo enseñarlo en la interfaz va como propuesta en el artifact, con antes y después, para que Jürgen elija.
   - 3: una línea libre no debe absorber lo que les falta a los fijos futuros. Decide la regla más segura y anótala.
   - 4: un fijo apagado se queda apagado aunque cambie cómo se detecta (por grupo o por comercio).
3. Tests unitarios en `YalaTests/FlujoMesQueNoCuadra/`. Actualiza la cobertura en `qa/coverage/cash-flow-plan.json` (o `cashflow-waterfall-chart.json` si el área es esa); si toca otro archivo de cobertura, anótalo y pide paso con `preguntar-bot`.

## Qué NO hay que tocar
- Nada fuera de `toca`. En particular, nada de vistas ni de `Localizable.xcstrings` (lo tiene otra sesión), ni `Yala/Services/ErrorReporting/` (sesión de Sentry).
- Sin migraciones ni cambios de esquema. Si hiciera falta algo de CloudKit, Supabase o el gateway, déjalo listo y avísalo con `preguntar-bot` (lo despliega Dan).
- Si necesitas datos de Sentry, pídelos con `preguntar-bot`.

## Cómo se sabe que está bien
Con la semilla realista, el mes en curso cuadra con su partida explicada; una línea libre no se come lo de los fijos futuros; un fijo apagado no reaparece al cambiar de clave. Tests del lote y la suite de flujo en verde.

## Reglas de siempre
- Máquina: Mini (16 GB, disco justo). Es lógica con tests unitarios: un solo simulador como mucho (tope 1 en la Mini). Si necesitas un dispositivo, tienes permiso para el iPhone 14 de QA por DeviceMCP. En el iPhone 14 está la cuenta real de Google de Jürgen con TestFlight: no modifiques datos existentes; si creas algo, que se llame `PRUEBA-…`, bórralo al final y lístalo en el cierre. Nunca crees nada en Compartido ni en grupos, nunca cierres sesión, no fuerces restauraciones ni desinstales o reinstales TestFlight. El teléfono personal de Jürgen no se usa.
- Pipeline serial en la Mini: limpia sims muertos y DerivedData de sesiones cerradas; compila con `xcodebuild -jobs 2` sin simulador booteado; bootea 1 simulador; corre los tests; apágalo y bórrale los datos. No solapes compilación, simulador y pruebas.
- Pruebas de interfaz: no deberían hacer falta. Si las corres: solo las que toca el cambio y la suite completa una sola vez al final; si una falla 2 veces por timeout, anótala como inestable y sigue; tope total de 30 min; ninguna espera de más de 3 min sin escribir avance. Antes de compilar mira la carga: si otra sesión compila en la Mini y la carga pasa los núcleos, espera en tramos cortos.
- Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y limpia los simuladores que usaste; quita tu worktree tras el merge. No lo preguntes.
- Arranca sobre `origin/2.3.1`, sin esperar a otros PR. Haz un solo fetch y rebase antes de abrir tu PR.
- Commits y PR sin firma de IA. Si encuentras un ticket nuevo, créale o enlázale su card.
- No te saltes pasos ni inventes accesos, credenciales ni decisiones de seguridad: si falta algo así, `BLOQUEANTE:`. Lo menor y reversible lo decides tú y lo anotas.
- Al terminar: PR a `2.3.1` en auto-merge y cierra apenas el CI esté en marcha, sin esperar el verde. Si queda rojo, lo recoge el destrabe nocturno.
- Entrega: artifact visual de Claude (no Markdown ni PDF) con lo arreglado, las cifras antes y después y la propuesta de cómo enseñar la partida, en lenguaje de usuario.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar».

## Paso 0 — decisiones (resueltas en semi; Jürgen eligió A en la 1)

1. **Regla `.claude/rules/ingreso-gasto.md` (fuera del toca).** A, decisión de Jürgen en el chat: se actualiza el párrafo en el mismo PR y se anota en el cierre como fuera del toca.
2. **Hallazgos 1 y 2: dónde vive la partida.** En la lógica, no en la vista: `FlujoMotorMes/FlujoPartidaDeSaldo.swift` (nuevo) y un campo nuevo en `CashFlowMonth` que la lleva por motivo (ajustes de saldo, transferencias, grupos, tipo de cambio). El tipo de cambio es el resto, así que la partida suma exactamente «cierre − (empezaste + entró − salió)»; un test con una sola divisa fija que ese resto es 0 (si el motor perdiera algo, saldría ahí). `FlujoDetalleMesLogica` (vista) no se toca: su «ajuste» ya es la misma resta, y un test fija la paridad.
3. **Hallazgo 1: reproducirlo.** Semilla `realista` sembrada en un test unitario con `now` fijo; primero se mide de qué motivo sale la diferencia antes de decidir si es bug o partida legítima.
4. **Hallazgo 3: regla de la línea libre.** Gastos: una línea libre absorbe solo lo variable de «otros», nunca lo que les falta a los gastos fijos (en ningún mes que se proyecta): esconder un compromiso fijo dentro de una línea vaga infla el saldo proyectado, el lado peligroso. Ingresos: sigue absorbiendo (una línea libre «Sueldo» y el sueldo fijo son el mismo dinero; contar dos veces un ingreso es el lado peligroso). Sin cambio de esquema.
5. **Hallazgo 4: fijo apagado que cambia de clave.** Un fijo está apagado si su clave está apagada o si lo está la del mismo lado y grupo al otro nivel (grupo ↔ comercio de ese grupo). Encenderlo de nuevo retira las dos. La preferencia sincronizada no cambia de formato.
6. **Cobertura.** `qa/coverage/cash-flow-plan.json`; tests en `YalaTests/FlujoMesQueNoCuadra/`.
7. **Sin interfaz.** Nada de vistas ni textos: la propuesta de cómo enseñar la partida va en el artifact con antes y después.
