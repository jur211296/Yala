Yala
# Quitar las trabas que quedan al navegar: Flujo de caja, Bandeja, «Todo el tiempo», filtros de Registros y la nube al subir (tirones 2.3.1 · 7)
---
esfuerzo: high
cierre: cierra-sola
depende: Yala/tirones-2-3-1-arranque-y-pagos
card: tablero-tirones-2-3-1-7-flujo-de-caja-bandeja-to-dijd
toca: Yala/App/ViewModels/CashFlowPlanViewModel.swift, Yala/App/Views/Reports/CashFlow/, Yala/App/ViewModels/InboxViewModel.swift, Yala/App/ViewModels/RecordsViewModel.swift, Yala/App/Logic/Rendimiento231/, Yala/Services/CloudSync/CloudSyncEngine.swift, YalaTests/Rendimiento231b7/, docs/rendimiento-2-3-1/, tickets/backlog/2026-12-05-tirones-2-3-1-7-trabas-restantes.md, tickets/done/2026-12-05-tirones-2-3-1-7-trabas-restantes.md, tickets/backlog/2026-12-05-sesion-cerrada-tras-cerrar-a-la-fuerza.md, encargos/lanzados/2026-12-05-tirones-2-3-1-7-trabas-restantes.md
---

Autorizado por Jürgen (5-dic 14:53 Lima, t2274u). Sigue la serie de los tirones de 2.3.1 (pedido del 4-dic: «la aplicación tiene que sentirse fluida y tiene que ir a los fotogramas adecuados de un iPhone»). Lee `docs/rendimiento-2-3-1/README.md` y los cierres de las sesiones 1 a 6 (PR #1334, #1338, #1340, #1341, #1342 y el de «arranque y pagos»).

**Trabas que dejaron las sesiones de hoy y que nadie cubre** (mide cada una antes de arreglarla, con la muestra de la traza que lo justifica; si no hay muestra, el primer paso es medirla):
1. Al entrar a Flujo de caja la app se congela casi 1 s mientras calcula la proyección: sácala del hilo principal o hazla por tramos (molde `PanelViewModel.fetchTransactionsInSlices` / `CesionDelHilo`).
2. Con la Bandeja abierta, el Panel de atrás se recalcula cada vez que apruebas algo: que espere oculto como las demás páginas (`PaginaOcultaEspera`).
3. Al volver al Panel después de elegir «Todo el tiempo» en Registros se traba ~2 s.
4. Cada vez que vuelves a Registros rehace todos los filtros aunque nada haya cambiado: guarda el resultado con una firma y no lo rehagas si no cambió.
5. Lo que queda del ciclo de la nube que frena la pantalla al subir muchos cambios (ver el cierre de «ciclo de la nube», PR #1340).
6. **Solo investigar, sin arreglar:** una vez, al matar la app desde el Mac, volvió con la sesión cerrada; no se repitió. Busca en el código qué puede cerrar la sesión al arrancar tras un cierre forzado (token, Llavero, 401 sin reintento: mira `tickets/backlog/personal-sync-does-not-retry-a-401-with-a-forced-token-refresh.md` y su par de Grupos) y deja el ticket `tickets/backlog/2026-12-05-sesion-cerrada-tras-cerrar-a-la-fuerza.md` con hipótesis, cómo reproducirlo y propuesta, enlazado a la card tablero-investigar-tras-cerrar-la-app-a-la-fuerz-qglq.

**Medir** antes y después en el iPhone 14 por DeviceMCP, en Release, con la semilla de volumen (`DevSeedVolumenRegistros`). Pruebas en `YalaTests/Rendimiento231b7/`. Lo que el usuario ve no cambia.

**Reglas.**
- iPhone 14: tiene TestFlight 2.3.1 con la cuenta REAL de Jürgen. Ahí ningún dato suyo se modifica; si creas datos de prueba, márcalos `PRUEBA-TIRONES` y bórralos todos antes de cerrar; nunca tocas Compartido, no cierras sesión ni reinstalas esa app. En Yala Dev no inicias sesión con su cuenta. Su teléfono personal no se usa.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por DeviceMCP; si está ocupado, sigue con otra cosa. Apaga y borra los simuladores que usaste.
- Commits y PR sin firma de IA. No cambies la versión ni subas a TestFlight. No despliegues nada.
- Cierra con el PR en auto-merge, sin esperar el CI ni el merge; si queda rojo, lo recoge el destrabe nocturno.
- El informe de cierre va como artifact visual de Claude, con el antes y el después medidos.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR. Las ampliaciones del
> toca (D2, D4) las autorizó el bot de Frank el 5-dic por la tarde.

**D1 · Flujo de caja: ¿fuera del hilo principal o por tramos?** → Por tramos en el hilo principal, cediendo con
`CesionDelHilo` entre etapas, y se publica al final (cortado, no publica nada).
Por qué: el cálculo lee `@Model` (movimientos, cuentas, líneas) y SwiftData no deja pasarlos a otro hilo sin copiar la
historia entera. Alternativa descartada: un actor con DTOs; reescribe el motor del mes y cambia lo que se ve.

**D2 · Bandeja: ¿dónde vive la espera del Panel?** → En la hoja de la Bandeja de `PanelSheetsModifier.swift` (fuera del
toca, autorizado): `setPageShown(false)` al aparecer; `setPageShown(true)` + `reloadOnAppearIfStale()` al cerrar.
Por qué: es el único sitio que sabe que la hoja tapa el Panel. Alternativa descartada: detectarlo en `InboxViewModel`;
no conoce al Panel.

**D3 · «Todo el tiempo» → Panel: ¿se arregla sin medir?** → No: primero la traza en el iPhone 14. Si la causa es el
Panel recalculando por el período compartido, se arregla dentro del toca si se puede; si pide `PanelViewModel.swift`,
se consulta.
Por qué: el encargo pide la muestra antes del arreglo, y #1339 ya recortó parte (394-447 ms medidos ahí).

**D4 · Volver a Registros: ¿firma en el ViewModel o en la vista?** → Firma (`RegistrosPasadaFirma`) dentro de
`RecordsViewModel.applyFiltersInSteps`: con la misma que la última publicada, no repite la pasada. La vista
(`RecordsStandaloneView.swift`, autorizada) solo se toca si hace falta.
Por qué: el ViewModel ve todo lo que la pasada lee. Lo que no se compara barato (registros, tasas, enlaces de grupo)
entra por `StoreSaveCounter` y `dataVersion`, como la firma de Flujo de caja. Con cambios sin guardar, siempre recalcula.

**D5 · Nube al subir muchos cambios: ¿qué pieza?** → El índice de tabla entera del drain (`buildLookups` → `indexType`,
60-74 ms): indexar solo las filas que el History nombra. El eco del pull (46-54 ms) y Grupos (fuera del toca) quedan
medidos en «Encontrado».
Por qué: es lo único de #1340 dentro del toca y crece con el tamaño de la tabla, no con los cambios.

**D6 · Sesión cerrada tras cierre forzado** → Solo ticket con hipótesis, repro y propuesta; ningún cambio de código.

**D7 · Medición** → Copia de perfilado Release-Dev con `DEBUG` solo en la copia, xctrace en el iPhone 14 con Yala Dev
y la semilla de volumen; nunca la app de TestFlight de Jürgen.

### Decidido en marcha (tras medir en el iPhone 14)

**D1 bis · El calculador del Flujo** → Medido: entrar congelaba 865 ms; 422 ms dentro de
`CashFlowProjectionCalculator.calculate` y 247 de ellos en `FlujoMotorMesEntrada.movimientos` (lo real y la historia,
3.100 registros). El bot de Frank autorizó la opción A: dos parámetros opcionales en el calculador
(`movimientosCalculados`, `historiaCalculada`; con `nil`, lo de siempre) y el ViewModel los calcula por tramos. Nada
más en `Yala/App/Logic/Calculators/`. Además, la pantalla de configuración calculaba sus sugerencias (168 ms) en el
instante en que asoma antes de leer el plan: ahora espera a `planCargado`.

**D3 bis · «Todo el tiempo» → Panel** → No se toca `PanelViewModel`. Medido sin el ruido de Device MCP: 1,45 s de hilo
principal, pero ya cedido por etapas (peor racha 147 ms, ningún bloqueo >250 ms). Bajarlo pide reducir el trabajo del
Panel con «Todo el tiempo», no cederlo: queda en «Encontrado».

**D5 bis · El test de cableado del drain** → `YalaTests/CloudSync/DrainUnitClockUnreadableTests.swift` (fuera del toca)
cita literalmente la firma de `buildLookups`; se actualizan sus dos literales y el scan incluye `indexRows`, sin cambiar
lo que fija. Es consecuencia directa de D5.
