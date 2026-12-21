Yala
# Lote nocturno 2.4: cierre de sesiones web desde iPhone, partículas del splash, expulsión de grupos y borrado de metas en la nube
---
card: YAL-32
escrito: 2026-12-20
toca: Yala/Services/CloudSync/CloudSessionSignOut.swift, Yala/Services/ConnectedBrowsers/ConnectedBrowsersClient.swift, Yala/App/Views/SplashScreenView.swift, Yala/App/AppBootstrapper.swift, Yala/Services/CloudSync/CloudSyncEngine.swift, YalaTests/GroupJoinerIdentityConsumerTests.swift, YalaTests/Metas24/MetasNubeSyncTests.swift, YalaTests/LoteNocturno20261220/, tickets/backlog/removed-self-cleanup-only-if-no-active-row.md, tickets/done/removed-self-cleanup-only-if-no-active-row.md, tickets/backlog/2026-12-10-metas-nube-borrado-bajo-v17-y-test-de-subida.md, tickets/done/2026-12-10-metas-nube-borrado-bajo-v17-y-test-de-subida.md, tickets/done/2026-12-20-lote-nocturno-splash-grupos-metas-web-signout.md
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Tanda nocturna sin choques del 20-dic-2026 sobre la rama `2.4`. Junta cuatro tareas chicas de `2.4` que no requieren decisiones de UI ni de producto de Jürgen, no dependen de ningún PR abierto y tienen `toca:` completamente disjunto del destrabe diario de `gateway/`. No se toca `Yala.xcodeproj/project.pbxproj`.

Cards de Linear incluidas en este lote (ciérralas al terminar con `/cerrar-total`):
1. **YAL-32** — Cerrar sesión en el iPhone también cierra las sesiones de Yala web (`Yala/Services/CloudSync/CloudSessionSignOut.swift`, `Yala/Services/ConnectedBrowsers/ConnectedBrowsersClient.swift`).
   - `ConnectedBrowsersClient` ya implementa `POST api/dispositivo/sesiones/cerrar-todas`.
   - En `CloudSessionSignOut`, antes de revocar/limpiar el token de sesión del dispositivo, llama en modo best-effort (con timeout corto y sin bloquear ni fallar el cierre de sesión local si no hay red o si el endpoint devuelve error) al cierre de todas las sesiones web.
   - Agrega pruebas unitarias en `YalaTests/LoteNocturno20261220/` cubriendo éxito, fallo de red sin trabar el cierre local, y que se llama antes de borrar las credenciales.
2. **YAL-518** — A veces las partículas de la pantalla de inicio siguen animándose con Yala ya abierta (`Yala/App/Views/SplashScreenView.swift`).
   - Medido en 5 de 24 aperturas (1 de cada 5): si la pantalla de inicio se cierra justo al terminar la espera de 800 ms, `onDisappear` cancela la tarea tarde y el temporizador de 20 Hz arranca sin detenerse, gastando batería y colgando XCUITests 60 s por toque.
   - Revisa el ciclo de vida del `Task` y del `Timer` en `SplashScreenView.swift`: comprobar `Task.isCancelled` (y un flag de vista desaparecida si aplica) justo después de la espera y antes de crear/programar el temporizador, y garantizar que `onDisappear` invalide cualquier temporizador vivo y cancele la tarea.
   - Agrega prueba unitaria de regresión en `YalaTests/LoteNocturno20261220/`.
3. **YAL-119** — Si te expulsan de un grupo y vuelves, el arranque decide con la fila equivocada (`Yala/App/AppBootstrapper.swift`, `YalaTests/GroupJoinerIdentityConsumerTests.swift`, ticket `tickets/backlog/removed-self-cleanup-only-if-no-active-row.md`).
   - Decisión de Jürgen ya tomada (2026-09-06): **manda la fila activa, no se borra nada**.
   - El limpiado de «me expulsaron» en `AppBootstrapper` (bloque «Removed-self») debe correr **solo si ninguna fila mía en esa zona está `active`**, usando `GroupExpenseService.resolveAllCurrentUserMembers`.
   - Retira la entrada de `AppBootstrapper` del allowlist de `GroupJoinerIdentityConsumerTests` y actualiza los comentarios que remitían al ticket.
   - Fija por test los 3 casos: (a) canónica `active` + gemela `removed` ⇒ no borra; (b) canónica `removed` + gemela `active` ⇒ no borra; (c) todas mis filas `removed` ⇒ corre el limpiado.
   - Mueve el ticket de `tickets/backlog/removed-self-cleanup-only-if-no-active-row.md` a `tickets/done/removed-self-cleanup-only-if-no-active-row.md`.
4. **YAL-131** — Metas en la nube: subir también lo borrado antes de actualizar el servidor (`Yala/Services/CloudSync/CloudSyncEngine.swift`, `YalaTests/Metas24/MetasNubeSyncTests.swift`, ticket `tickets/backlog/2026-12-10-metas-nube-borrado-bajo-v17-y-test-de-subida.md`).
   - En `CloudSyncEngine`, apunta también el tombstone de una meta borrada cuando el Worker declara nivel < 17 (`noteSuppressedTableRow`) para que se re-encole y suba al pasar a v17.
   - Añade en `YalaTests/Metas24/MetasNubeSyncTests.swift` (siguiendo el molde de `CreditCardCycleSyncTests`) una prueba de extremo a extremo del tramo 16 → 17 con metas creadas, editadas y borradas en nivel 16 que llegan consistentes al servidor al subir a 17.
   - Mueve el ticket de `tickets/backlog/2026-12-10-metas-nube-borrado-bajo-v17-y-test-de-subida.md` a `tickets/done/2026-12-10-metas-nube-borrado-bajo-v17-y-test-de-subida.md`.

## Qué NO hay que tocar
- No toques `gateway/`, `webapp/` ni `Yala.xcodeproj/project.pbxproj`.
- No cambies textos ni UI visible (ninguna de estas 4 tareas cambia pantallas ni pide decisiones de diseño).
- No despliegues nada a producción ni staging.

## Cómo se sabe que está bien
- Compilación única y pruebas filtradas en verde para los 4 bloques (cierre de sesiones web, cancelación de partículas del splash, expulsión/reingreso de grupos y subida 16→17 de metas con borrado).
- `/gate` y checklist de nube en verde (por `AppBootstrapper` y `CloudSyncEngine`).
- Nota de cierre en `tickets/done/2026-12-20-lote-nocturno-splash-grupos-metas-web-signout.md`.

## Reglas operativas obligatorias
- **Tanda nocturna autónoma:** nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar».
- **Compilación y pruebas:** compila una vez y corre los tests filtrados sin recompilar (`build-for-testing` + `test-without-building` / `qa/scripts/pruebas-rapidas.sh`).
- **Simuladores y seguridad del iPhone 14 / Yala Dev:** tienes permiso explícito para usar hasta un segundo simulador o el iPhone 14 de QA por DeviceMCP si hiciera falta (tope: 2 simuladores en la Max y 1 en la Mini). Si usas el iPhone 14 o Yala Dev, hazlo solo en modo prueba o con la cuenta de staging; nunca toques el dispositivo personal de Jürgen ni datos reales.
- **Sin firma de IA:** commits y PR van sin firma de IA (ni Co-Authored-By de IA); el hook la rechaza.
- **Auto-merge sin esperas:** sigue sobre la rama base `2.4` que haya, rebasa una sola vez antes de abrir el PR, deja el PR en auto-merge (`gh pr merge --auto`) y cierra apenas el PR quede abierto con el CI en marcha. Nunca esperes a que el CI termine ni a que entre otro PR.
- **Límite de compactaciones:** si la sesión pasa de 5 compactaciones, cierra con PR parcial limpio y deja un encargo de continuación listo.
- **Entregable visual y cierre:** termina con `/cerrar-total`, genera un **artifact visual de Claude** con el resumen del lote y sus verificaciones (nunca solo Markdown), y asegúrate de que el cierre incluya las secciones **«Saltado o asumido sin preguntar»**, **«Decidido sin consultar»** y **«Lección»**.


## Paso 0

*Decidido por la sesión nocturna, sin nadie delante (se auto-contesta, `grill-encargo`).*

- **Dónde se cierra Yala web:** en los seis `CloudAuthService.shared.signOut()` de `CloudSessionSignOut` (cerrar sesión
  en sus tres celdas, desasociar Grupos, borrar la cuenta en sus dos caminos, «Empezar de cero» del Welcome). La llamada
  va en la línea anterior, sin envolver `signOut()`: los source-scan del cierre leen esa línea literal.
- **Techo:** 3 s, con el molde de continuación única de `PushTokenSignOutSeam`. Sin sesión o sin web para el build, no
  pide nada.
- **Splash:** la entrada y el temporizador pasan a un objeto con una sola parada (`SplashContinuousAnimations`); el
  `@State` suelto no sirve tras `onDisappear`. Espera inyectable para reproducir la carrera en una prueba.
- **Expulsión:** las zonas candidatas también salen de la resolución plural, no del flag; corre solo con alguna fila mía
  expulsada y ninguna activa (`pendingApproval` no cuenta como activa: la decisión dice `active`).
- **Metas:** el borrado se apunta en el mismo conjunto que el alta y el cambio (separarlo pedía `SyncCapability`); la
  subida emite tombstone para lo apuntado que ya no existe. Requiere dos líneas en `AccountLinkReemit.swift`, fuera del
  `toca:`: sin ellas el borrado apuntado se descarta al subir. Nadie más lo toca (`turno_merge.py ver`).
