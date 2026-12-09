---
id: 2026-12-06-fallas-visibles-2-3-1
status: done
priority: low
area: "cierre de sesión, puerta de Grupos"
created: 2026-12-06
updated: 2026-12-07
owner: frank
source: "encargo «fallas visibles de 2.3.1» (6-dic-2026), lo que quedó fuera de su `toca:`"
card: tablero-esperas-sin-techo-del-cierre-de-sesion-q-2un0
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

## Arreglo (lote «cierre de sesión y pruebas» de 2.3.1, 7-dic-2026)

- [x] **El desregistro corta de verdad a los 4 s.** `PushTokenSignOutSeam.clearForSignOut` espera con una continuación
  que se reanuda con lo primero que llegue (molde `AppAttestClient.awaitRefresh`) y cancela la petición al vencer. Test
  `YalaTests/CierreSesion231/DesregistroAvisosCortaTests`: con la petición colgada sin atender la cancelación, vuelve a
  los 4 s; con el `withTaskGroup` de antes (mutante) no volvía en 8 s.
- [x] **Tras el arm, techo de 60 s al cambio en caliente.** `PersonalContainerSwap.attemptSignOutSwap` espera el cambio
  como mucho `signOutSwapCeiling` (`awaitBounded`). Vencido: con el almacén nuevo ya montado devuelve `.swapped` (la
  persona entra en la app y el re-arranque termina detrás); sin él, `.ceilingReached` (los cuatro cierres dejan la fase
  en `.awaitingRelaunch` y `ContentView` arma la pantalla de reabrir al apagarse `inPlaceSwapInFlight`). El cambio no se
  cancela: corre en su propia tarea. No cambia qué se borra ni cuándo se arma. Test
  `YalaTests/CierreSesion231/TechoTrasElArmTests`.

**Por qué 60 s:** el cambio normal tarda unos segundos (re-arranque de un almacén vacío), así que solo lo alcanza uno
atascado, y nadie se queda más de un minuto mirando «Cerrando sesión…».

**Sin medir en un aparato:** el simulador monta con espejo y el cambio en caliente se salta, así que la salida tras el
techo no se pudo provocar con la app real (como dice la regla de `swiftui-ds.md`).
