Yala
# Mascota 4/4: terminar la Gota al entrar a tu cuenta, en iCloud, la nube, la divisa y la invitación, y abrir el PR
---
card: YAL-728
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-ui: si
toca: Yala/App/Views/Onboarding/WelcomePrivateICloudGateView.swift, Yala/App/Views/Onboarding/WelcomeGroupsGateView.swift, Yala/App/Views/Onboarding/WelcomeCloudSignInView.swift, Yala/App/Views/Groups/FullModeActivationFinaleView.swift, Yala/App/Views/Onboarding/RestoreProgressView.swift, Yala/App/Views/Settings/CloudProgressStepsView.swift, Yala/App/Views/Accounts/CambioDeDivisa/CambioDeDivisaPantalla.swift, Yala/App/Views/Onboarding/WelcomeInviteOpeningView.swift, Yala/App/DesignSystem/MascotaEsperas4/, Yala/Resources/es.lproj/MascotaEsperas4.strings, YalaTests/MascotaEsperas4/, YalaTests/EficienciaMemoriaPorVuelta/MemoriaPorCicloTests.swift, tickets/done/mascota-esperas-4-cuenta-icloud-nube-divisa-invitacion.md
---

Escrito: 2026-12-23. Jürgen dio el OK para relanzarla ese día en su 1:1 (t2562u: «1. Encola antes de barrido»). Esta sesión va **antes del barrido final de 2.4 y del cierre con TestFlight**, para que estas cinco pantallas entren en el TestFlight de 2.4.

## Contexto

La cuarta sesión de la mascota (YAL-728) se cortó de golpe el 23-dic a las 14:00 (hora de Lima), sin abrir PR. Había dejado hechas las cinco pantallas y sus textos, y la suite completa ya había corrido con un fallo en una prueba de memoria por revisar (`MemoriaPorCicloTests`). Le faltaba revisar esa prueba, verificar y abrir el PR.

El encargo original está en `encargos/lanzados/2026-12-23-mascota-esperas-4-cuenta-icloud-nube-divisa-invitacion.md` (puede estar solo en el worktree viejo o en el respaldo). Las maquetas aprobadas están en `docs/propuestas/2026-12-22-maquetas-bandeja-y-esperas/`.

**Dónde está el trabajo sin commit:**
- En la **Max**: el worktree `/Users/max-jur/Claude/worktrees/Yala-2026-12-23-mascota-esperas-4-cuenta-icloud-nube-divisa-invitacion` (rama `encargo/2026-12-23-mascota-esperas-4-cuenta-icloud-nube-divisa-invitacion`), con los cambios sin commit, y el respaldo `/Users/max-jur/Claude/tmp-frank/respaldo-mascota-4-2312.tgz` (65 archivos: las vistas, `Yala/App/DesignSystem/MascotaEsperas4/`, las 16 tablas `MascotaEsperas4.strings`, `YalaTests/MascotaEsperas4/`, las capturas y la nota del ticket).
- En la **Mini**: el mismo respaldo está copiado en `/Users/jur/Claude/tmp-frank/respaldo-mascota-4-2312.tgz` (mismo SHA-256 que el de la Max).
- El respaldo incluye también `panel/src/labels.ts`, que **no es de esta sesión** (agrega una etiqueta de widget). No lo restaures ni lo subas.

## Qué hay que hacer

1. Averigua en qué máquina estás (`hostname`). Recupera el trabajo en **tu** worktree nuevo, sin tocar ni borrar el worktree viejo de la Max:
   - Si estás en la Max y el worktree viejo existe, copia desde ahí los archivos cambiados y nuevos de la sesión (todo `git status --short` salvo `panel/src/labels.ts`).
   - Si no, extrae el respaldo: en la Max desde `/Users/max-jur/Claude/tmp-frank/respaldo-mascota-4-2312.tgz`; en la Mini desde `/Users/jur/Claude/tmp-frank/respaldo-mascota-4-2312.tgz`, o si ahí no está, `scp max:/Users/max-jur/Claude/tmp-frank/respaldo-mascota-4-2312.tgz .` (o desde la Max con `scp max-jur@<host>`). Extrae en una carpeta temporal y copia al worktree solo los archivos de la sesión, sin `panel/src/labels.ts`.
   - Compara con `origin/2.4`: si alguna vista cambió en `2.4` desde que nació la rama vieja, adapta el cambio de la mascota encima, sin perder lo que entró.
2. Revisa el fallo de `MemoriaPorCicloTests` (`YalaTests/EficienciaMemoriaPorVuelta/MemoriaPorCicloTests.swift`): decide con evidencia si lo causa esta sesión o si ya fallaba o es inestable en `origin/2.4` (córrela sobre la base sin tus cambios). Si lo causa esta sesión, arréglalo. Si no, no cambies la prueba salvo que sea imprescindible y deja la evidencia en el cierre.
3. Revisa que cada pantalla siga su maqueta aprobada: entrar a tu cuenta (D3), restaurar desde iCloud (C1), activar la nube (C3), cambiar la divisa (C2) y abrir una invitación (C6). Con la mascota apagada, la pantalla de hoy; con «Reducir movimiento», la Gota quieta.
4. Compila una vez y corre las pruebas filtradas de `YalaTests/MascotaEsperas4/` y `MemoriaPorCicloTests`; la suite completa, una sola vez antes del PR.
5. Capturas de antes y después (claro y oscuro) en `capturas/` del worktree; si las del respaldo siguen valiendo, úsalas. Actualiza la nota en `tickets/done/mascota-esperas-4-cuenta-icloud-nube-divisa-invitacion.md`.
6. Abre el PR contra `2.4` con auto-merge.

## Qué NO hay que tocar

- La lógica de cuenta, iCloud, nube, cambio de divisa e invitaciones: solo cambia lo que se ve mientras espera.
- `panel/src/labels.ts` y cualquier archivo del respaldo que no sea de esta sesión.
- El worktree viejo de la Max y los respaldos: no los borres ni los modifiques.
- Las pantallas de las sesiones 1 a 3 de la mascota, `gateway/`, `webapp/` y `Web/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.

## Cómo se sabe que está bien

Las cinco pantallas muestran la Gota como en su maqueta aprobada; con la mascota apagada se ve la pantalla de hoy. `MemoriaPorCicloTests` queda explicada o arreglada con evidencia, las pruebas nuevas en verde, capturas de antes y después, y PR a `2.4` abierto en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto o ya hay un PR de esta sesión, no lo dupliques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Pruebas de interfaz: solo las que toca el cambio; 2 timeouts = inestable, se anota y se sigue; tope de 30 min.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».
