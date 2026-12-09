Yala
# Nube 2.4: hora atrasada, alta nacida en la nube con datos ajenos y cruce de dos teléfonos (opción A de cada una)
---
toca: Yala/Services/CloudSync/HLC.swift, Yala/Services/CloudSync/CloudSyncEngine.swift, Yala/Services/CloudSync/Groups/GroupsSyncClient.swift, Yala/Services/CloudSync/PrefsOutbox.swift, Yala/App/Views/Onboarding/WelcomeCloudSignInView.swift, YalaTests/WelcomeOtherAccount/WelcomeOtherAccountTests.swift, YalaTests/CloudSync/ClockAheadServerCapTests.swift, YalaTests/CloudSync/HLCTests.swift, YalaTests/LoteDecisionesNube/, qa/cloud/g42_01_claim_and_cutover_cas.sql, qa/cloud/g42_01_rollback.sql, qa/cloud/g42_01-remote.sh, qa/coverage/cloud-sync-hlc.json, qa/coverage/cloud-born-cloud-signup.json, qa/coverage/cloud-backend-schema.json, tickets/backlog/phone-with-the-clock-behind-loses-after-seeing-the-row.md, tickets/done/phone-with-the-clock-behind-loses-after-seeing-the-row.md, tickets/backlog/born-cloud-sign-up-over-mirror-imported-rows-skips-the-corpus-check.md, tickets/done/born-cloud-sign-up-over-mirror-imported-rows-skips-the-corpus-check.md, tickets/backlog/claim-takeover-races-the-leader-cutover-without-cas.md, tickets/done/claim-takeover-races-the-leader-cutover-without-cas.md, tickets/backlog/2026-12-09-decisiones-nube-reloj-alta-cruce-2-4.md, tickets/done/2026-12-09-decisiones-nube-reloj-alta-cruce-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-con-la-hora-del-iphone-atrasada-tu-edici-6wpl
---

Lote de 2.4 (tres piezas, un PR). Jürgen decidió el 2026-12-09 (t2325u, «lo recomendado hazlo y encolalo») la **opción A recomendada** en tres de las cuatro medidas que dejó el lote L23 «Entrar y salir de la cuenta en la nube» (PR #1396, ya en `2.4`). Ninguna está hecha todavía: comprueba igual en `git log origin/2.4` que nadie las tocó desde el 8-dic. La cuarta (movimiento borrado que reaparece) va en otro encargo en paralelo, `nube-2-4-movimiento-borrado-que-reaparece`: no toques `MigrationWorkExecutor.swift` ni sus pruebas.

Cada pieza tiene su card y su ticket; el ticket trae el análisis completo en su sección «Medido en el lote L23»: léelo antes de cada pieza.

## 1. Con la hora del iPhone atrasada, tu edición ya no se pierde sin aviso (opción A)
Card `tablero-con-la-hora-del-iphone-atrasada-tu-edici-6wpl`. Ticket `phone-with-the-clock-behind-loses-after-seeing-the-row` → done.
- Lo que vive la persona hoy: con el reloj del teléfono atrasado más de 5 min, un gasto que otro ya cambió se edita aquí y la edición pierde en el servidor sin aviso; el teléfono queda divergente.
- **Opción A:** integrar **sin guarda de deriva** el HLC que baja del servidor (`HLCClock.observePulled`, en los tres pulls: personal en `CloudSyncEngine`, Grupos en `GroupsSyncClient`, preferencias en `PrefsOutbox`) **y** que `HLCClock.send` mida la deriva contra `max(hora de pared, último HLC visto del servidor)`: si la hora del servidor ya va por delante, la del teléfono no es la referencia. Así `send` no lanza `ClockDriftError` sin fin en un teléfono atrasado de forma fija (ese es el motivo por el que la opción ingenua no era segura).
- Usa `YalaTests/CloudSync/ClockAheadServerCapTests.swift` como molde del banco; la prueba nueva va en `YalaTests/LoteDecisionesNube/`. Casos: teléfono atrasado una hora integra y su siguiente edición gana; `send` no lanza en ese teléfono; un teléfono con la hora ADELANTADA sigue acotado como hoy (la guarda de 5 min no se afloja para el reloj propio adelantado).

## 2. Una cuenta nueva en la nube no sube datos de iCloud de otra persona (opción A)
Card `tablero-crear-una-cuenta-nueva-en-la-nube-puede-t8vf`. Ticket `born-cloud-sign-up-over-mirror-imported-rows-skips-the-corpus-check` → done.
- Lo que vive la persona hoy: si al crear la cuenta nueva en la nube el teléfono ya traía filas bajadas del Apple ID, el motor las podía subir a la cuenta nueva (los datos de quien es dueño de ese Apple ID, en la cuenta de otra persona).
- **Opción A:** que el alta pase también por «dejar iCloud aparte antes de firmar»: quitar la exclusión `if case .bornCloud = activeEntry { return false }` de `WelcomeCloudSignInView.leavesICloudAsideInsteadOfSigningIn` y ajustar su comentario. Reusa una pantalla que ya existe; **ningún texto nuevo**.
- Ojo con el alcance: la puerta solo se activa con las condiciones vivas de `WelcomeLeaveICloudBeforeSignIn` (hay datos locales, no hay sesión…), así que el alta limpia de una instalación nueva no ve ningún cambio. Comprueba ese caso con una prueba (alta sin datos: sigue igual).
- `YalaTests/WelcomeOtherAccount/WelcomeOtherAccountTests.swift` fija hoy el cuerpo de esa función (líneas ~105-122): ajústalo a la regla nueva. Pruebas nuevas en `YalaTests/LoteDecisionesNube/`. Como es un cambio visible para quien se da de alta con datos locales, captura el flujo en el simulador (antes y después) para el cierre.

## 3. Dos teléfonos que se cruzan al activar ya no se pisan en el servidor (opción A)
Card `tablero-si-dos-telefonos-se-cruzan-en-el-servido-4fg0`. Ticket `claim-takeover-races-the-leader-cutover-without-cas` → done **solo si queda completa**.
- Lo que vive la persona hoy: si dos teléfonos reclaman la cuenta o cortan la migración en el mismo instante, el segundo puede volver a subir todos sus datos encima. Carrera de milisegundos; en producción había 0 perfiles con migración en curso al medirlo.
- **Opción A:** una migración nueva `g42_01` con CAS en los DOS UPDATE: el relevo (`claim_account`: `… and migrated_at is null and migration_updated_at = v_updated`, releer y clasificar si no hay `found`) y el cutover (`migration_progress('cutover')`: `… and leader_device_id = p_device_id`, `other_leader` si no).
- **Pendiente conocido:** el ticket dice que el cuerpo vivo de `migration_progress` no está en el repo. Hay pistas: `qa/cloud/fixtures/migration_progress.g15_02.functiondef.sql`, `qa/cloud/fixtures/claim_account.g16_04.functiondef.sql`, `qa/cloud/g15_01_account_kind.sql` (que transforma el cuerpo y declara md5 esperados) y `g31_01_claim_recutover_after_return_to_icloud.sql` (md5 `776dac35…`). Intenta reconstruir el cuerpo vigente de las dos funciones a partir de esas migraciones y **verifica que el md5 coincide** con el que la última migración exige. Si coincide, escribe `qa/cloud/g42_01_claim_and_cutover_cas.sql` (con el mismo guard de md5 que usan g15_01/g31_01), su `g42_01_rollback.sql` y su `g42_01-remote.sh` siguiendo el patrón de `g41_01`, y pruébalo en local con dos sesiones y `pg_sleep` si hay banco local.
- **Si no puedes verificar el md5:** no inventes el cuerpo. Entrega solo el CAS del relevo en `claim_account` (la parte que sí tiene fixture y md5 verificable), deja el ticket en `backlog` con una nota fechada de qué falta («Dan debe volcar el cuerpo vivo de `migration_progress`») y di `BLOQUEANTE:` en el cierre.
- **No despliegues nada:** aplicar `g42_01` en staging o producción lo hace Dan. En el cierre, pídele a Dan exactamente qué correr y en qué orden, y di que **no vale hasta que lo aplique**. La sonda a staging solo con `test@yala-app.pe` y sin buscar su contraseña.

## Qué NO hay que tocar
- Ningún texto visible nuevo, ningún despliegue, nada de `gateway/`, nada de `MigrationWorkExecutor.swift` (es del encargo paralelo).
- Si para la pieza 1 hay que tocar un archivo que no está en el `toca:` (por ejemplo `MigrationSnapshotUploader.swift`, que llama a `send`), `BLOQUEANTE:` y di cuál; no lo edites.

## Cómo se sabe que está bien
- Cada pieza con su prueba nueva en `YalaTests/LoteDecisionesNube/` (la 3, con su banco SQL si lo hay) y su mutante comprobado.
- Cada ticket cerrado backlog → done con su card enlazada (la 3 según lo de arriba); el ticket del lote `tickets/backlog/2026-12-09-decisiones-nube-reloj-alta-cruce-2-4.md` → done.
- Suite `YalaTests` entera una sola vez al final; interfaz solo de lo tocado (bienvenida/alta con datos, activación de la nube), dentro del tope de 30 min.

## Decisiones citadas
Jürgen, 2026-12-09, t2325u: «2 lo recomendado hazlo y encolalo», sobre las decisiones del L23:
- a) Si la hora del iPhone está atrasada: **A** (integrar sin guarda y `send` mide la deriva contra la hora del servidor).
- b) Si una cuenta nueva en la nube trae datos de iCloud de otra persona: **A** (que el alta pase también por «dejar iCloud aparte»).
- c) Si dos teléfonos se cruzan al activar la nube: **A** (CAS en los dos UPDATE tras volcar el cuerpo de `migration_progress`; lo despliega Dan).

## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Reglas
- Antes de empezar: mira en `git log origin/2.4`, en los PR mergeados recientes y en las cards de done o in qa si algo de esto ya está hecho. Si lo está, no lo repitas: enlaza el PR en la card y anótalo en el cierre.
- Trabaja en un worktree propio desde `origin/2.4` (ver `ramas-base.conf`: Yala → 2.4) y abre el PR contra `2.4`. Rebasa una sola vez sobre `origin/2.4` justo antes de abrir el PR; nunca esperes el CI ni el merge de otro PR. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI (si el PR queda en rojo, lo toma el destrabe nocturno). Toma el turno de merge con `turno_merge.py`. Commits y PR van sin firma de IA.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2 (tienes permiso para un segundo simulador allí). Al cerrar, apaga y borra los simuladores que usaste.
- Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador). El iPhone 14 tiene la cuenta REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error.
- El iPhone personal de Jürgen (iPhone 18 Pro Max) no se usa nunca.
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas. Lo que sea diseño de UI o de producto sin decisión de Jürgen no se inventa: se deja como propuesta con opciones en el cierre.
- Pruebas nuevas en su propia subcarpeta (la del `toca:`), cada una comprobada con su mutante (quitar el arreglo la pone en rojo).
- Tickets por archivo: cada card de este lote cierra su ticket (backlog → done) en el mismo PR. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario y en español neutro latinoamericano (si hay cambio visible, con capturas antes y después lado a lado). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- El cierre lleva las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Nadie va a contestar preguntas durante la sesión (Jürgen no puede): ante una duda o un menú, elige la opción recomendada, sigue y anótalo en «Decidido sin consultar».
- Termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (semi, sin nadie que conteste): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · Pieza 1: ¿dónde vive «el último HLC visto del servidor» que usa `send`?** → En memoria, en `HLCClock.serverReference`; `CloudSyncEngine.loadClock` la conserva al recargar el reloj.
Por qué: persistirla pide un campo en `SyncCursor.swift`, fuera del `toca:`. Sin persistir, tras relanzar `send` puede volver a lanzar hasta el primer HLC que baje o hasta que la hora de pared alcance al reloj: acotado por cuánto va atrasado el teléfono, no «para siempre». Alternativa descartada: UserDefaults (fuga entre tests y una clave nueva que inventariar). Queda como propuesta en el cierre.

**D2 · Pieza 1: ¿un remoto que no supera al reloj propio se integra?** → No: `.alreadyAhead`, el reloj no se mueve; la referencia del servidor sí sube.
Por qué: `send`/`sendLocal` ya emiten por encima; así el teléfono con la hora propia adelantada queda igual que hoy. Alternativa descartada: integrar siempre (contador +1 sin ganar nada y cambia los tests de `.alreadyAhead`).

**D3 · Pieza 1: los casos del banco viejo que fijaban la guarda (remoto un día por delante = rechazo)** → Se invierten: ahora se integran. Es el precio aceptado de la opción A (un servidor sin `hlc01` contagia el adelanto).

**D4 · Pieza 2** → Se quita la exclusión `.bornCloud` de `leavesICloudAsideInsteadOfSigningIn`; sin texto nuevo. Prueba de alcance: alta sin datos locales no ve cambio. Capturas antes/después en el simulador.

**D5 · Pieza 3: ¿se puede reconstruir el cuerpo vivo de `migration_progress`?** → Sí: `fixtures/migration_progress.g15_02.functiondef.sql` (md5 `14fc5e2c…`) más la sustitución de `g17_01` da `776dac35…`, que es el md5 que `g17_01-local-test.sh` fija como final y el que `g31_01` midió vivo en los dos entornos; ninguna migración posterior toca la función. Se hace la opción A completa: `g42_01` TRANSFORMA `migration_progress` (molde g17_01, guarda de md5 e inversa exacta) y re-crea `claim_account` con guarda sobre el md5 final de `g31_01`. Se verifica con un banco local de dos sesiones y `pg_sleep`. Alternativa descartada: solo el relevo (B), innecesaria si el md5 cuadra.

**D6 · `.claude/rules/swiftdata-cloudkit.md` dice «con la guarda de deriva»** → No se toca (fuera del `toca:`, y la sesión paralela puede editarlo). Se reporta en el cierre.

**D7 · El ticket del lote `2026-12-09-decisiones-nube-reloj-alta-cruce-2-4.md` no existe** → Se crea directamente en `tickets/done/` con las tres piezas y la card.

**D8 · Base** → rama desde `origin/2.4` (ya lo es: HEAD = `origin/2.4`), PR contra `2.4`.
