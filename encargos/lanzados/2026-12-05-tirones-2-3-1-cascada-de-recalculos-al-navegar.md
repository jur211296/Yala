Yala
# Tirones 2.3.1 · 1 — Cerrar la cascada de recálculos al navegar
---
esfuerzo: high
cierre: cierra-sola
card: tablero-tirones-2-3-1-1-cerrar-la-cascada-de-rec-qqe3
depende: #1334
pruebas-ui: si
toca: Yala/App/Models/SessionState.swift, Yala/Services/CloudSync/Groups/GroupsSyncClient.swift, Yala/App/Logic/Rendimiento231/, Yala/App/Views/Planning/BudgetsListView.swift, Yala/App/Views/Planning/ScheduledPaymentsView.swift, Yala/App/ViewModels/BudgetsViewModel.swift, Yala/App/Views/Groups/GroupsContainerView.swift, Yala/App/Views/Groups/GroupDetailView.swift, Yala/App/Views/Inbox/InboxView.swift, Yala/App/Views/Compartido/, YalaTests/Rendimiento231/, docs/rendimiento-2-3-1/
---

Primera sesión de arreglo de la serie de tirones de 2.3.1. El informe con las trazas está en
`docs/rendimiento-2-3-1/README.md` (léelo primero, causa 1).

El informe y este encargo viven en `docs/rendimiento-2-3-1/` desde el PR de la sesión de tirones (https://github.com/jur211296/Yala/pull/1334); si aún no está en `origin/2.3.1`, léelos en esa rama.

## Medición que lo justifica

Con la cuenta real de Jürgen (TestFlight 2.3.1, 3.078 registros, iPhone 14), abrir Flujo de caja recalculó a la vez
Registros (341 ms), Estadísticas (754 ms) y el Panel (617 ms), los tres ocultos: congelamientos de 1,07 y 1,52 s. El
disparador: `.appliesPendingRemoteChanges` sube `dataVersion` al aparecer cualquier pantalla si hubo un aviso
`NSPersistentStoreRemoteChange`, y ese aviso llega con CADA guardado de cualquier almacén (también la contabilidad de la
nube cada 60 s y el pull de Grupos, que marca pendiente aunque solo bajara el eco de lo propio).

La sesión del 5-dic ya hizo que el Panel, Estadísticas y Registros ocultos no recalculen (`PaginaOcultaEspera`). Quedan
dos cosas.

## Qué se pide

1. **Que el aviso de cambio remoto solo marque pendiente cuando cambió algo que la app enseña.** Medir primero en un
   build de prueba (sondas temporales, no se commitean) de qué almacén viene cada aviso
   (`userInfo["storeURL"]`) durante 10 min de uso con la nube activa; si los del almacén de contabilidad de la nube
   (`YalaSyncMeta*`) son la mayoría, ignorarlos en el observador (`AppBootstrapper.observeRemoteStoreChanges` está
   fuera de `toca:`: el cambio es de una línea; si hace falta más, avisa con `BLOQUEANTE:`). Y que
   `GroupsSyncClient` marque pendiente solo con `lastAppliedPageChangedData`. iCloud privado (CloudKit) tiene que
   seguir avisando: es la única señal de lo que baja de otro iPhone.
2. **El resto de páginas montadas pasa por `PaginaOcultaEspera`**: Presupuestos, Pagos planificados, Grupos, detalle de
   grupo, Bandeja y Compartido escuchan `dataVersion` y recalculan ocultas. Mismo molde que el Panel y Registros: los
   observadores con la página oculta apuntan; la aparición calcula. Ampliar `YalaTests/Rendimiento231/` (cableado).
3. **Medir antes y después en el iPhone 14** con `-uitest -uitest-seed-volumen` (3.100 registros, Release-Dev) y, si
   hay un TestFlight nuevo con el arreglo del 5-dic, con la cuenta real (solo lectura, regla del 4-dic). Guion: Más →
   Flujo de caja → Registros → Panel, y cambiar el período en Registros.

## Meta

Ninguna navegación entre pestañas recalcula una página que no se ve. Cambiar de pestaña tras un guardado: un solo
recálculo (el de la página que aparece), sin congelamientos de más de 250 ms con 3.100 registros.

## No tocar

El modelo de datos, el esquema de iCloud y la cadencia del ciclo de la nube (encargo 2). Sin firma de IA.
## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · Base de la rama** → la rama nace de `origin/2.3.1` con el PR de páginas ocultas (#1334) fusionado encima, porque
`PaginaOcultaEspera` vive ahí y aún no ha entrado. Al abrir el PR se rebasa sobre `origin/2.3.1` si #1334 ya entró.
Alternativa descartada: esperar al merge de #1334 (regla: no se espera a otros PR).

**D2 · Filtro del aviso remoto** → una pieza pura (`AvisoCambioRemoto.cuentaParaLaApp`, en `Logic/Rendimiento231/`)
decide por `userInfo["storeURL"]`: el almacén `YalaSyncMeta*` no cuenta; el resto y un aviso sin URL, sí. En
`AppBootstrapper.observeRemoteStoreChanges` es un `guard` al principio del observador (fuera de `toca:`, autorizado por
el encargo). Ignora el aviso entero, también sus ganchos de cola (dedup, drenajes), porque todos esperan un import de
iCloud y la contabilidad de la nube nunca lo es. Alternativa descartada: filtrar también el almacén de Grupos — su pull
ya avisa por su cuenta (punto D3) pero el encargo pide solo la contabilidad, y medir decide.

**D3 · Grupos** → `applyPulledPage` marca pendiente solo con `lastAppliedPageChangedData`, que ya se calcula justo antes.

**D4 · Medir antes de filtrar** → sonda temporal (no se commitea) que imprime el almacén de cada aviso. Se mide donde
haya nube activa y sin chocar con la sesión de la Mini por el iPhone 14; si no hay forma de medir 10 min con la nube en
el teléfono esta noche, el filtro se aplica igual (la contabilidad no guarda nada que la app enseñe: es correcto aunque
no fuera la mayoría) y el cierre dice qué se midió y qué no.

**D5 · Molde por página** → Grupos, detalle de grupo y detalle de persona de Compartido ya cargan SIEMPRE en su
`onAppear` (`setContext` → `loadData`): ahí basta con que el observador de `dataVersion` no recalcule oculto. Presupuestos
y Pagos planificados NO recargan al aparecer (solo calculan): apuntan en un `@State` de la vista y la aparición recarga
lo apuntado. Sin tocar `ScheduledPaymentsViewModel` (fuera de `toca:`).

**D6 · Bandeja** → no lleva puerta: es una hoja del Panel, solo existe mientras se ve, y su `isRootPageShown` es el del
Panel que la presenta. Un test de cableado fija que solo se monte como hoja; si un día pasa a página, ese test cae.
Lo que sí recalcula con la Bandeja delante es el Panel de debajo (fuera de `toca:`): va a «Encontrado».

**D7 · Tests** → ampliar `YalaTests/Rendimiento231/` con la pieza del aviso (tabla) y el cableado de las cinco páginas
y de `GroupsSyncClient`/`AppBootstrapper` (source-scan, molde de `PaginaOcultaEsperaCableadoTests`), con mutante.
