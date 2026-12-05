Yala
# Tirones 2.3.1 · 1 — Cerrar la cascada de recálculos al navegar
---
esfuerzo: high
cierre: cierra-sola
pruebas-ui: si
toca: Yala/App/Models/SessionState.swift, Yala/Services/CloudSync/Groups/GroupsSyncClient.swift, Yala/App/Logic/Rendimiento231/, Yala/App/Views/Planning/BudgetsListView.swift, Yala/App/Views/Planning/ScheduledPaymentsView.swift, Yala/App/ViewModels/BudgetsViewModel.swift, Yala/App/Views/Groups/GroupsContainerView.swift, Yala/App/Views/Groups/GroupDetailView.swift, Yala/App/Views/Inbox/InboxView.swift, Yala/App/Views/Compartido/, YalaTests/Rendimiento231/, docs/rendimiento-2-3-1/
---

Primera sesión de arreglo de la serie de tirones de 2.3.1. El informe con las trazas está en
`docs/rendimiento-2-3-1/README.md` (léelo primero, causa 1).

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
