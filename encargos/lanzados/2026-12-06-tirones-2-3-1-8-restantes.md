Yala
# Tirones 2.3.1 · 8: Planificación, pestaña Más, Flujo de caja, Estadísticas y volver del segundo plano
---
toca: Yala/App/Logic/Calculators/ProjectedFlowBuilder.swift, Yala/App/ViewModels/StatisticsViewModel.swift, Yala/App/ViewModels/CashFlowPlanViewModel.swift, Yala/App/Views/Reports/CashFlow/, Yala/App/Views/Statistics/DetailContainerView.swift, Yala/App/ViewModels/DetailContainerViewModel.swift, Yala/App/ViewModels/StatisticsRecalculation.swift, Yala/Services/FilterService.swift, Yala/App/Views/Statistics/CategoriesTabView.swift, Yala/Services/Spotlight/SpotlightIndexService.swift, Yala/App/Views/Panel/Sections/PanelHeroSection.swift, Yala/App/ViewModels/PanelViewModel.swift, Yala/Services/ErrorReporting/, Yala/App/Views/Planning/PlanningView.swift, Yala/App/Views/Planning/BudgetsListView.swift, Yala/App/Views/More/MoreView.swift, YalaTests/Tirones231Lote8/, docs/rendimiento-2-3-1/, tickets/backlog/2026-12-06-tirones-2-3-1-8.md, tickets/done/2026-12-06-tirones-2-3-1-8.md
esfuerzo: high
cierre: cierra-sola
depende: Yala/estabilidad-2-3-1-memoria-y-sesion
card: tablero-tirones-2-3-1-8-planificacion-pestana-ma-hj64
---

OK de Jürgen (6-dic 08:29 Lima): lote de los tirones que quedan, solo en la Max, después del lote de estabilidad. Un PR.

## Qué queda
Lee `docs/rendimiento-2-3-1/verificacion/README.md` («Qué queda y por qué», con pilas simbolizadas de 2.3.1 (2)) y los tres encargos que dejó esa verificación: `docs/rendimiento-2-3-1/verificacion/encargos/06-proyeccion-de-lo-no-planificado.md`, `07-estadisticas-al-entrar.md` y `08-volver-del-segundo-plano-y-pestanas.md`. Esta sesión hace los tres, más lo que se vio después:
- Al entrar a Planificación todavía se calcula Presupuestos y se arma la página entera (casi medio segundo).
- Al pasar a la pestaña Más, la pantalla se congela un tercio de segundo.
- En Flujo de caja quedan tres cálculos lentos.
Si por el tamaño no entran todos, termina primero lo que más se nota al usuario (Flujo de caja, Planificación, Más) y deja lo demás anotado en el ticket. Mide antes y después con la misma ruta y los mismos scripts de la verificación (`docs/rendimiento-2-3-1/verificacion/scripts/`), en Yala Dev o en el iPhone 14 por DeviceMCP. Nada de esto se sube a TestFlight en esta sesión.

## Reglas de siempre
- Pruebas: primero simulador y Yala Dev. Tienes permiso para un segundo simulador (tope 2 en la Max) o el iPhone 14 de QA por DeviceMCP. En el iPhone 14 está la cuenta real de Google de Jürgen con TestFlight: no modifiques datos existentes; si creas algo, que se llame `PRUEBA-…`, bórralo al final y lístalo en el cierre. Nunca crees nada en Compartido ni en grupos, nunca cierres sesión, no fuerces restauraciones ni desinstales o reinstales TestFlight. El teléfono personal de Jürgen no se usa.
- Commits y PR sin firma de IA. Si encuentras un ticket nuevo, créale o enlázale su card.
- No te saltes pasos ni inventes accesos, credenciales ni decisiones de seguridad: si falta algo así, `BLOQUEANTE:`. Lo menor y reversible lo decides tú y lo anotas.
- Si el cambio se ve, guarda `capturas/antes.png` y `capturas/despues.png` en el worktree y lístalas en el cierre.
- Al terminar: PR a `2.3.1` en auto-merge y cierra apenas el CI esté en marcha, sin esperar el verde. Si queda rojo, lo recoge el destrabe nocturno.
- Entrega: artifact visual de Claude (no Markdown ni PDF) con lo arreglado y lo medido, en lenguaje de usuario.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar».

## Paso 0 — decisiones (resueltas en semi; Jürgen aprobó en vivo la ampliación del toca)

1. **Qué medir y cómo.** Las pilas de la verificación (trazas de TestFlight 2.3.1 (2) que siguen en la Max, simbolizadas con
   su dSYM) dicen qué es cada tirón; el antes/después de este lote se mide con los mismos scripts de la ruta, en Yala Dev
   optimizado con semilla de volumen (Release-Dev + DEBUG en una copia) en el iPhone 14, o en el simulador si el teléfono
   no está libre. No se sube nada a TestFlight.
2. **Flujo de caja: los tres cálculos lentos** (medidos): «Al 30 tendrías» rehacía la proyección entera (~140 ms), los
   saldos por mes recorrían cada registro una vez por mes (~50-60 ms) y el calculador del plan. → «Al 30» reusa lo ya
   convertido y va por etapas; los saldos, una pasada acumulada por tramos (suma exacta en `Decimal`, mismas cifras).
3. **Proyección de lo no planificado (encargo 06).** Con plan, el precálculo por tramos también convierte, y
   `planRemaining` lo recibe: el Panel deja de convertir 3.078 registros de una vez. Mismas cifras (tests de paridad).
4. **Estadísticas (encargo 07).** La primera pasada calcula la proyección en su propio tramo cediendo; la carga de
   registros va por tramos y una sola vez (antes, dos lecturas completas en la primera entrada).
5. **Más y Planificación.** Causa medida en las pilas: Panel, Estadísticas y Registros leen la pestaña elegida en su
   `body` (`onChange(of: selectedMainTab)`), y cada cambio de pestaña las repinta ocultas. → la lectura pasa a un
   modificador propio (`AlCambiarLaPestanaPrincipal`). Toca `PanelView.swift`, `PanelShell.swift` y
   `RecordsStandaloneView.swift`, fuera del `toca:` original: **Jürgen lo aprobó en vivo (opción A)**.
6. **Sentry (encargo 08, punto 3):** es decisión de producto; se mide y se propone, no se apaga.
7. **Lo que no entre** (héroe de Estadísticas, Spotlight en segundo plano, `computeMoney` del héroe del Panel, el
   disparador del recálculo al desplazar el Panel) queda anotado en el ticket con su medida.
