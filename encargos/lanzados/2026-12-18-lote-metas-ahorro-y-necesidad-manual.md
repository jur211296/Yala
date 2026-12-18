Yala
# Ahorro hacia metas y necesidad puesta a mano: que iPhone y web cuenten igual
---
toca: Yala/App/Logic/Metas24/MetasServicio.swift, Yala/App/Logic/Metas24/MetasEntradas.swift, YalaTests/Metas24/AhorroTransferencia/, webapp/src/worker/lecturas/metas.ts, webapp/test/metas.test.ts, Yala/App/Logic/Calculators/InsightsCalculator.swift, Yala/App/Logic/Helpers/NeedTrendHelper.swift, Yala/App/ViewModels/PanelViewModel.swift, webapp/src/worker/lecturas/estadisticas.ts, YalaTests/NecesidadManual/, webapp/test/lote-necesidad-manual/, tickets/done/2026-12-18-lote-metas-ahorro-y-necesidad-manual.md
cierre: cierra-sola
esfuerzo: high
card: YAL-557
escrito: 2026-12-18
pruebas-ui: no
---

Fecha: 2026-12-18

Escrito: 2026-12-18 08:55 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Lote de hallazgos de la noche del 17 al 18-dic que tocan la app y la web, autorizado por Jürgen el 18-dic en el chat de Frank (decisión t2469u, recibo `01MA4NSR3YXKJAH76WPP83WEPR`).

Cards en Linear (ciérralas con el mismo PR):
- **YAL-557** (Media, v2.4): Pasar dinero a tu cuenta de ahorros no llena la meta (iPhone y web). https://linear.app/yala-pe/issue/YAL-557
- **YAL-567** (Baja, v2.4): Distribución y los filtros de Estadísticas ignoran la necesidad puesta a mano (app y web). https://linear.app/yala-pe/issue/YAL-567

## Contexto
1. **YAL-557.** `MetasEntradas.swift` dice que una transferencia que entra desde una cuenta sin metas se reparte entre las metas. Pero `MetasServicio.leer` (~L187) solo carga los registros de las cuentas que usan las metas, así que la pata que sale nunca llega: `cuentasPorPar` no conoce el origen y la transferencia se salta (`MetasEntradas.swift:55-58`). Los tests pasan porque reciben las dos patas. Efecto: transferir 1,000 a Ahorros deja la meta en 0 y los 1,000 sin asignar. La web copia la regla (`webapp/src/worker/lecturas/metas.ts` ~L193). Reproducido en la web con datos inventados; en iOS no se ejecutó.
2. **YAL-567.** Si marcas a mano un gasto «opcional» como «esencial», la Comparativa y los presupuestos te hacen caso, pero Distribución y los filtros por necesidad del Panel y de Estadísticas siguen usando la de la subcategoría. En la app: `InsightsCalculator`, `NeedTrendHelper` y `PanelViewModel`; en la web: `necesidadDe` en `webapp/src/worker/lecturas/estadisticas.ts`. La regla correcta ya existe: `effectiveNeed(need_override, subcategoría)`, como en `webapp/src/worker/lecturas/comparativa.ts`.

## Qué se pide

### 1. Pasar dinero a ahorros llena la meta (YAL-557)
- Reproducir primero en un test de `MetasServicio` con una transferencia real (las dos patas guardadas, origen en una cuenta sin metas).
- Arreglar iOS para que la pata de origen llegue al cálculo (cargar también los registros de las cuentas de origen de esas transferencias, o resolver el origen de otra forma acotada), y después la web con la misma regla.
- Pruebas en `YalaTests/Metas24/AhorroTransferencia/` y en `webapp/test/metas.test.ts`.

### 2. La necesidad puesta a mano manda en todas las pantallas (YAL-567)
- En la app, que Distribución y los filtros por necesidad del Panel y de Estadísticas usen la necesidad puesta a mano cuando existe, igual que la Comparativa.
- En la web, que `necesidadDe` reciba también `need_override` y lo prefiera.
- Pruebas en `YalaTests/NecesidadManual/` y `webapp/test/lote-necesidad-manual/`.

## Qué NO hay que tocar
- El esquema de metas y de movimientos.
- El reparto entre varias metas más allá de lo necesario para este caso.
- La Comparativa y los presupuestos (ya respetan la necesidad manual).
- `shared-core/` (lo trabaja otra sesión, YAL-527); si hiciera falta algo mínimo ahí, anótalo y evita cambiar su comportamiento de presupuestos.

## Cómo se sabe que está bien
- Transferir 1,000 a Ahorros desde una cuenta sin metas suma 1,000 a la meta y no los deja sin asignar, igual en iPhone y web, con test en los dos lados.
- Un gasto con la necesidad puesta a mano cuenta con esa necesidad en todas las pantallas, en la app y en la web.
- Compilación y pruebas de la app y de la web en verde.

## Pruebas y dispositivos
- Pipeline serial de Yala: limpiar (simuladores muertos, DerivedData de sesiones cerradas, cachés de XcodeBuildMCP de worktrees que ya no existen) → compilar UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, `-derivedDataPath` propio) sin simulador encendido → encender 1 simulador → correr pruebas filtradas con `test-without-building -only-testing:…` → apagarlo. No solapes compilación, simulador y tests. La suite completa, una sola vez antes del PR.
- Permiso explícito para usar un segundo simulador (tope: 2 simuladores en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (`python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador sin reintentar en bucle. Reglas obligatorias del iPhone 14 de QA:
  - Solo `Debug-Dev` y cuenta `test@yala-app.pe`. Nunca instales un build Debug encima del Yala de TestFlight.
  - No toques datos reales ni modifiques los existentes. Todo registro de prueba debe llamarse `PRUEBA-…` y borrarse antes de cerrar (lista de lo creado y borrado en el cierre).
  - Nada en Compartido ni en grupos reales. No cierres sesión, no fuerces restaurar, no desinstales, reinstales ni actualices TestFlight.
  - Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Reglas de la sesión
- Rama base: `2.4`. Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- PR contra `2.4` en auto-merge apenas quede abierto; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, un `Closes` por cada card del lote.
- Commits y PR sin firma de IA.
- No despliegues nada a Cloudflare/Supabase ni ejecutes envíos reales o SQL en vivo. Si hace falta aplicar una migración o desplegar, deja la nota con los pasos para Dan.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero (API de pago, créditos, servicios con cobro) no se corre.
- Si algo de este encargo contradice una card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- No toques los `.ckdb` sin commitear de `~/Yala`.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Si hay cambio visible, capturas antes y después en `capturas/`, listadas en el cierre.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.
- Termina con `/cerrar-total`.

## Paso 0 (sesión, 2026-12-18)

Ficheros y qué cambia (nota, modo semi):
- `Yala/App/Logic/Metas24/MetasServicio.swift`: `leer` trae también la pata de origen de cada transferencia que entra a una cuenta de metas (un fetch por `transferPairID != nil`, filtrado en memoria); `foto` mete esas patas en las filas para que `MetasEntradas` conozca el origen. Además `foto` ya descartaba las patas de cuentas sin metas aun con `todasLasCuentas`: también se arregla.
- `MetasEntradas.swift`: sin cambio de regla (solo comentario si hace falta).
- `webapp/src/worker/lecturas/metas.ts`: lee las patas de origen por `transfer_pair_id` y las pasa a `entradas`, fuera del saldo.
- YAL-567 app: `InsightsCalculator` (Distribución), `NeedTrendHelper`, `PanelViewModel` (filtros), y fuera del toca `Yala/Services/FilterService.swift` (filtro de Estadísticas y Registros), `RecentRecordsWidget.swift` (punto de necesidad, como ya hace `RecordRowView`) y `GlobalSearchView.swift` (buscar por necesidad).
- YAL-567 web: `estadisticas.ts` (`necesidadDe` con `need_override`), y fuera del toca `registros.ts` (filtro por necesidad, espejo de `FilterService`).

Decisiones:
- Regla: la puesta a mano manda siempre; sin ella, la de la subcategoría, y sin categoría «sin clasificación» (se conserva la regla vigente de esas pantallas).
- Pata de origen sin cuenta o huérfana: se sigue sin repartir (no se sabe el origen).
- Fallo del fetch de patas de origen: se registra en DEBUG y se sigue como antes (no rompe la lectura).
