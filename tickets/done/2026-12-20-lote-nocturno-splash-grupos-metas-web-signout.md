---
id: 2026-12-20-lote-nocturno-splash-grupos-metas-web-signout
status: done
priority: medium
area: "connected-browsers-web, onboarding-flow, groups-members-admin, metas-2-4"
created: 2026-12-20
updated: 2026-12-20
card: "YAL-32, YAL-518, YAL-119, YAL-131"
source: "Lote nocturno del 20-dic-2026 (encargo 2026-12-20-lote-nocturno-2026-12-20-splash-grupos-metas-web-signout)"
---

# Lote nocturno 2.4: cierre de sesiones web desde el iPhone, partículas del splash, expulsión de grupos y borrado de metas en la nube

## Qué cambia para quien usa Yala

1. **Cerrar sesión en el iPhone cierra también Yala web** (YAL-32). Antes de soltar la sesión del teléfono, Yala pide a
   la web que cierre todas las sesiones de la cuenta. Sin red, con la web caída o con un rechazo, el cierre del teléfono
   sigue igual, con un techo de 3 s. Va en los seis cierres de `CloudSessionSignOut`: cerrar sesión (nube, privada y
   solo grupos), desasociar la cuenta de Grupos, borrar la cuenta y «Empezar de cero» del Welcome.
2. **Las partículas de la pantalla de inicio se paran al irse** (YAL-518). Si la pantalla se iba justo cuando terminaba
   la espera de 800 ms, se quedaba un temporizador de 20 Hz vivo con Yala abierta: gastaba batería y colgaba XCUITests.
3. **Si te expulsan de un grupo y vuelves, el arranque ya no borra el grupo** (YAL-119). Manda la fila activa.
4. **Una meta borrada con el Worker en 16 se borra también en el servidor al pasar a 17** (YAL-131).

## Qué se tocó

- `Yala/Services/ConnectedBrowsers/ConnectedBrowsersClient.swift`: `ConnectedBrowsersSignOut.closeWebSessionsBestEffort`.
- `Yala/Services/CloudSync/CloudSessionSignOut.swift`: la llamada, en la línea anterior a cada
  `CloudAuthService.shared.signOut()`.
- `Yala/App/Views/SplashScreenView.swift`: `SplashContinuousAnimations` (entrada, temporizador y una sola parada).
- `Yala/App/AppBootstrapper.swift`: `removedSelfCleanupZones` + `RemovedSelfCleanupDecision`.
- `Yala/Services/CloudSync/CloudSyncEngine.swift`: el apunte del borrado y `enqueueSuppressedSavingsGoalTombstones`.
- `Yala/Services/CloudSync/AccountLinkReemit.swift` (fuera del `toca:`, dos líneas): la llamada desde la subida de versión.
- Pruebas: `YalaTests/LoteNocturno20261220/` (tres suites), la prueba de extremo a extremo en
  `YalaTests/Metas24/MetasNubeSyncTests.swift`, el allowlist de `GroupJoinerIdentityConsumerTests`.

## Cómo se probó

- Pruebas filtradas de los cuatro bloques en verde (25 casos), y la suite completa en el gate.
- Mutantes, uno por bloque, todos en rojo: sin la comprobación tras la espera del splash, sin «ninguna activa» en la
  expulsión, sin la llamada antes de un `signOut()` y sin el apunte del borrado de una meta.

## Decidido sin consultar

- **Los seis cierres, no solo «Cerrar sesión».** Todo gesto que suelta la sesión del teléfono cierra antes Yala web.
  Con la cuenta borrada la petición falla enseguida y no cambia nada.
- **La llamada va en su propia línea**, delante de `signOut()`, y no envuelve `signOut()`. Así los source-scan que
  fijan cada cierre siguen leyendo la misma línea.
- **La expulsión mira la resolución plural, no solo el flag**, también para elegir las zonas candidatas.
- **El borrado de una meta se apunta en el mismo conjunto** que el alta y el cambio. Separarlo pedía tocar
  `SyncCapability`. La subida lo distingue porque la meta ya no está.
- **`AccountLinkReemit.swift` fuera del `toca:`.** Sin esas dos líneas el borrado apuntado se descartaba en la subida.

## Fuera

- Que la pestaña de Yala web abierta vuelva a la pantalla de entrar en menos de un minuto se ve en el iPhone con la web
  abierta. Lo decide la web al recibir `cerrar-todas`, y esta tanda no la toca.
