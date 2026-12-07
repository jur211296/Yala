---
id: 2026-12-06-fallas-visibles-2-3-1
status: backlog
priority: low
area: "cierre de sesión, puerta de Grupos"
created: 2026-12-06
updated: 2026-12-06
owner: frank
source: "encargo «fallas visibles de 2.3.1» (6-dic-2026), lo que quedó fuera de su `toca:`"
---

# Esperas sin techo del cierre de sesión que el techo de la puerta no cubre

El lote «fallas visibles de 2.3.1» puso techo (180 s) a la vuelta al neutro de la puerta de Grupos ANTES del arm
(`CloudSessionSignOut.withNeutralReturnCeiling`). Quedan dos huecos fuera de los ficheros que ese lote podía tocar.
Ninguno está medido en un aparato: salen de leer el código.

## 1 · El desregistro del token de avisos no corta a los 4 s

`Yala/Services/CloudSync/Groups/PushTokenSignOutSeam.swift`, `clearForSignOut`: el plazo de 4 s va en un
`withTaskGroup` con `group.next()` + `cancelAll()`, pero el grupo espera a TODAS sus tareas al cerrar. Si la petición no
atiende la cancelación (el token de sesión o el de App Attest esperando), el cierre se queda ahí. Lo usan los cuatro
cierres (Ajustes, la hoja del Apple ID, la nube y la puerta). En la puerta ya lo acota el techo nuevo; en Ajustes, no.
Arreglo probable: la espera con una continuación que se reanuda con lo primero que llegue (molde de
`AttestSessionTokenLogic.refreshStallCeiling`, regla `gateway-attest.md`).

## 2 · Después del arm, el cambio de almacén en caliente puede tardar minutos

Con la celda solo-grupos, tras armar el borrado el cierre intenta el cambio en caliente
(`PersonalContainerSwap.attemptSignOutSwap`) con `inPlaceSwapInFlight` encendido. Su re-arranque
(`AppBootstrapper.rebootstrapAfterSwap` → `bootstrap(container:)`) encadena ~12 `awaitPersonalStoreReady`, cada uno con
techo de hasta ~240 s, y pasos de red. Mientras dure, la pantalla de reabrir no se arma (`ContentView.arm()` lo calla con
el remonte en vuelo) y lo que se ve es el progreso. Hace falta un techo con salida para esa fase, y vive en
`ContentView`/`PersonalContainerSwap`.

## Criterio de hecho

- [ ] El desregistro corta de verdad a los 4 s, fijado con un test que cuelgue la petición.
- [ ] Tras el arm, la pantalla de progreso termina en la de reabrir o en la app como mucho en un techo fijado con test.
