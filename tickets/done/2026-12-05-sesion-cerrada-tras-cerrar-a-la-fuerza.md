---
id: 2026-12-05-sesion-cerrada-tras-cerrar-a-la-fuerza
status: done
priority: medium
area: "cloud, auth"
created: 2026-12-05
updated: 2026-12-06
card: tablero-investigar-tras-cerrar-la-app-a-la-fuerz-qglq
source: "tirones de 2.3.1 · 7 (solo investigación); visto una vez en el cierre del ciclo de la nube (PR #1340)"
---

# La sesión de la nube se cerró tras cerrar la app a la fuerza

Una vez, al matar Yala Dev desde el Mac (`devicectl`, cierre forzado) mientras subía muchos cambios, la app volvió con
la sesión cerrada. No se repitió en tres intentos. Este ticket solo recoge la investigación: no hay arreglo.

## Lo que se sabe (leído del código el 2026-12-05)

- El arranque tras un cierre forzado no cierra la sesión por sí mismo. La sesión se pierde cuando el SDK de Supabase
  recibe un rechazo terminal al renovarla: `session_not_found`, `session_expired`, `refresh_token_not_found` o
  `refresh_token_already_used` **borran la sesión guardada antes de lanzar** (contrato fijado en
  `YalaTests/CloudSync/SupabaseSessionRenewalContractTests.swift`, `terminalRejection_removesTheStoredSession`). Un error
  de red o un 5xx la conservan.
- `CloudAuthService.forceRefreshAccessToken()` canjea el refresh token sin cola de una sola renovación: dos llamadas a
  la vez mandan dos canjes con el mismo token. La llaman el reintento por 401 de cada tramo de Grupos
  (`GroupsSyncClient`, retry-once) y `CloudMigrationController`.
- `signOut()` siempre deja el rastro `authSignedOut(reason: "user")`, también cuando lo llama el chequeo de la credencial
  de Apple: hoy el rastro no dice quién cerró.

## Hipótesis, de más a menos probable

1. **Renovación cortada o duplicada con rotación de refresh tokens.** Si el cierre forzado llega después de que el
   servidor rotó el token y antes de guardar la respuesta, el Llavero se queda con el token viejo; el arranque siguiente
   recibe `refresh_token_already_used` y el SDK borra la sesión. Lo mismo sin cierre forzado si dos tramos de Grupos
   reciben un 401 a la vez y renuevan en paralelo. Encaja con «subiendo muchos cambios». Inferido: no se comprobó si el
   SDK (2.50.0) junta las renovaciones concurrentes por dentro ni la ventana de reutilización de staging.
2. **El chequeo de la credencial de Apple** (`refreshCredentialStateIfNeeded`, en cada vuelta a primer plano) cierra la
   sesión con `.revoked` o `.notFound`. Un `.notFound` pasajero tras el relanzamiento cerraría la sesión. Rastro:
   `authCredentialRevoked` justo antes del cierre.
3. **Un cierre de sesión armado y sin terminar** (arm durable en `UserDefaults`, `CloudSessionSignOut`) que el arranque
   retoma y purga el Llavero (`CloudSessionRetirement.purgeIfArmed`). Exige un cierre previo a medias en ese teléfono.
   Rastros: `signOutWipeArmed`, `previousPersonSessionRetired`.
4. **Llavero ilegible al arrancar** (accesibilidad `AfterFirstUnlockThisDeviceOnly`): `CloudAuthKeychainStorage.retrieve`
   lanza y el SDK podría leerlo como «sin sesión» sin borrar nada. Inferido, sin el fuente del SDK.

## Cómo reproducirlo

- **Determinista (test):** sobre el andamio de `SupabaseSessionRenewalContractTests`, un servidor falso que rota el
  refresh token y rechaza su reutilización con `refresh_token_already_used`; dos `forceRefreshAccessToken()` en paralelo.
  Si la sesión desaparece, la hipótesis 1 queda probada sin el teléfono.
- **En el iPhone 14 (Yala Dev, cuenta de pruebas, nunca la de Jürgen):** punto de parada justo después de
  `client.refreshSession()` en `forceRefreshAccessToken()`, cerrar la app a la fuerza con el punto puesto y relanzar.

## Propuesta

1. **Instrumentar** antes de arreglar: en `forceRefreshAccessToken()`, un rastro con el código de error del SDK y
   `canRenewSession` antes y después; y que `signOut()` reciba el motivo real en vez de `"user"` fijo.
2. **Arreglo si se confirma la 1:** una sola renovación en vuelo (tarea compartida en `CloudAuthService`), con el test
   de contrato de arriba como red.
3. Relacionados: `personal-sync-does-not-retry-a-401-with-a-forced-token-refresh` y
   `groups-actions-do-not-retry-a-401-with-a-forced-token-refresh`. Si el canal personal empieza a renovar ante un 401,
   sin la cola única de la propuesta 2 multiplica la carrera de la hipótesis 1.

## Qué se hizo (lote de estabilidad 2.3.1, 2026-12-06)

- **Medido antes de arreglar:** con el `AuthClient` real y un servidor falso que rota el refresh token y rechaza su
  reutilización, dos `refreshSession()` a la vez **ya hacen un solo canje** en supabase-swift 2.50: el SDK las junta por
  dentro y la sesión sigue. La carrera de dos renovaciones del mismo proceso no explica el cierre. Queda fijado como
  contrato (`YalaTests/Estabilidad231/RenovacionUnicaDeSesionTests.sdk_juntaLasRenovacionesALaVez`).
- **Cola única en `forceRefreshAccessToken()`** (`SessionRenewalSingleFlight`), como pidió el encargo: quien llega con una
  renovación en vuelo espera su resultado. Hoy duplica lo que hace el SDK; queda como red si una versión nueva deja de
  hacerlo, y el contrato de arriba avisa.
- **Rastro con el motivo:** `signOut()` apunta quién lo pidió (`CloudAuthService.signOutReason`, valor de tarea; la firma
  la fijan varios source-scans): `apple-credential-revoked`, `apple-credential-not-found`, `apple-revocation-notice`, y
  `user` en el resto. Una renovación forzada que falla deja `forcedRenewalFailed` con el código del SDK o de red y si la
  sesión guardada seguía antes y después.

## Lo que sigue abierto

- **La hipótesis 1 que queda es la renovación cortada**: el cierre forzado llega después de que el servidor rote el token
  y antes de guardar la respuesta, y el arranque siguiente reusa el viejo. Ninguna cola del cliente lo evita; lo suaviza
  la ventana de reutilización del servidor de auth (sin medir: no se miró la configuración de staging ni de producción).
- La hipótesis 2 (credencial de Apple `.notFound` pasajera) ahora deja `authSignedOut reason=apple-credential-not-found`:
  si vuelve a pasar, el rastro del teléfono dice cuál fue.
