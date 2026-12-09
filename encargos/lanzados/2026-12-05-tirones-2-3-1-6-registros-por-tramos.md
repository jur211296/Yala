Yala
# Entrar a Registros sin congelarse: cargar por tramos y aplanar la lista (tirones 2.3.1 · 6)
---
esfuerzo: high
cierre: cierra-sola
card: tablero-tirones-2-3-1-6-entrar-a-registros-en-me-v5hp
toca: Yala/App/ViewModels/DetailContainerViewModel.swift, Yala/App/Views/Records/RecordsStandaloneView.swift, Yala/App/Views/Records/Components/, Yala/App/Logic/RecordsMonthSectionsLogic.swift, YalaTests/RendimientoRegistros231b/, tickets/backlog/2026-12-05-tirones-2-3-1-6-registros-por-tramos.md, tickets/done/2026-12-05-tirones-2-3-1-6-registros-por-tramos.md, encargos/lanzados/2026-12-05-tirones-2-3-1-6-registros-por-tramos.md
---

Sigue la serie de los tirones de 2.3.1 (pedido de Jürgen del 4-dic, t2252u y t2260u: «la aplicación tiene que sentirse fluida y tiene que ir a los fotogramas adecuados de un iPhone»). La encola Frank con el permiso de Jürgen t2264u: «si la sesión de los tirones encuentra cosas y pide nuevas sesiones, las encolas directamente».

**De dónde sale.** La sesión «Registros: entrar y cambiar de período sin congelarse» (PR #1338) bajó cambiar de período, pero **entrar a Registros sigue congelando ~530 ms; la meta es 250 ms**. Midió: ~265 ms de SwiftUI montando la página antes de cargar, 93 ms de `DetailContainerViewModel.loadData` síncrono en el `onAppear`, y ~150–200 ms de maquetación que recorre la lista VIEJA entera (meses → días → filas con `ForEach` anidados) antes de empezar a calcular. Lee primero `docs/rendimiento-2-3-1/README.md` y la sección «Fuera de este PR» del #1338.

**Base.** Si el #1338 ya entró en 2.3.1, parte de 2.3.1. Si no, parte de su rama (`encargo/2026-12-05-tirones-2-3-1-registros-entrar-y-filtrar`) y dilo en el PR. No toques `RecordsViewModel.swift` salvo lo mínimo para enchufar; si hace falta más, avisa con `BLOQUEANTE:`.

**Qué hacer.**
1. Leer en `DetailContainerViewModel` por tramos, con el molde de `PanelViewModel.fetchTransactionsInSlices` y `CesionDelHilo`, fuera del `onAppear` síncrono.
2. Aplanar la lista de Registros sin cambiar lo que se ve: un solo `ForEach` por mes con elementos planos e ids estables (o `List` si mide mejor), y guardar `monthOption` y `monthTitle` en vez de crear un `DateFormatter` por llamada.
3. Medir qué se monta al cambiar de pestaña hacia Registros.
4. Medir antes y después en el iPhone 14 por DeviceMCP, en Release, con la semilla de volumen (`DevSeedVolumenRegistros`). Pruebas en `YalaTests/RendimientoRegistros231b/`.

**Reglas.**
- Lo que el usuario ve no cambia: mismos meses, días, filas, orden, encabezados y saltos de mes. Si algo cambiaría a la vista, no lo hagas y anótalo.
- **iPhone 14 con la cuenta real de Jürgen (TestFlight 2.3.1): datos sin rastro.** Si mides ahí, solo creas datos de prueba marcados `PRUEBA-TIRONES` y los borras todos antes de cerrar; nunca tocas lo existente ni Compartido; no cierras sesión, no reinstalas, no instalas encima. En Yala Dev no inicias sesión con su cuenta. Su teléfono personal no se usa.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por DeviceMCP; si está ocupado, sigue con otra cosa y no reintentes en bucle. Apaga y borra los simuladores que usaste.
- Commits y PR sin firma de IA. No cambies la versión ni subas a TestFlight.
- Cierra con el PR en auto-merge, sin esperar el CI ni el merge; si queda rojo, lo recoge el destrabe nocturno.
- El informe de cierre va como artifact visual de Claude, con el antes y el después medidos.

## Paso 0

- **Base**: el PR #1338 ya está en `2.3.1` (último merge de la base): se parte de `origin/2.3.1`.
- **La lista plana y los títulos guardados se midieron y se descartan.** Con la lista plana (un `ForEach` por mes) y
  los títulos y el menú de meses guardados, en el iPhone 14: «Todo el tiempo» 523 → 535 ms de hilo, volver a Registros
  344 → 356 ms de microhang, y ninguna muestra de `monthTitle`/`DateFormatter` en la traza de antes. Lo caro es SwiftUI
  armando la página, no recorrer la lista. Sin ganancia medida no se sube: `RecordsTabView` (fuera del `toca:`) queda
  intacto. El diff descartado queda en las evidencias.
- **Lectura por tramos solo en Registros.** `DetailContainerViewModel` gana una lectura por tramos (`LecturaMovimientosPorTramos`,
  el molde del Panel) que no publica nada si la cortan; `loadData()` síncrono se queda para Estadísticas (fuera del encargo).
- **Lo que se ve no cambia**: la lista no se toca; la carga deja las mismas filas en el mismo orden (test de paridad).
- **Medición**: Yala Dev Release-Dev con `DEBUG` solo en el target, `-uitest -uitest-seed-volumen` (almacén de pruebas),
  iPhone 14 por cable en la Max, mismo guion por coordenadas que la sesión del #1338. No se toca la app de TestFlight ni
  la cuenta de Jürgen.
