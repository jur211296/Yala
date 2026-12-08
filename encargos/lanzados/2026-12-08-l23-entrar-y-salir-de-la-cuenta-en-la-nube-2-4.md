Yala
# Lote L23 · Entrar y salir de la cuenta en la nube (2.4)
---
toca: Yala/Services/CloudSync/CloudSyncEngine.swift, Yala/Services/CloudSync/CloudSyncRuntime.swift, Yala/Services/CloudSync/CloudSessionSignOut.swift, gateway/src/sync/routes.ts, gateway/src/sync/types.ts, gateway/test/sync.l23-nube.test.ts, YalaTests/LoteL23Nube/, YalaUITests/LoteL23Nube/, tickets/backlog/adopt-window-user-edit-uploads-the-value-the-mirror-wrote-over-it.md, tickets/done/adopt-window-user-edit-uploads-the-value-the-mirror-wrote-over-it.md, tickets/backlog/adopt-empty-backend-exit-leaves-the-window-unmeasured.md, tickets/done/adopt-empty-backend-exit-leaves-the-window-unmeasured.md, tickets/backlog/born-cloud-sign-up-over-mirror-imported-rows-skips-the-corpus-check.md, tickets/done/born-cloud-sign-up-over-mirror-imported-rows-skips-the-corpus-check.md, tickets/backlog/personal-loss-without-a-count-covers-own-edits-made-after-the-notice.md, tickets/done/personal-loss-without-a-count-covers-own-edits-made-after-the-notice.md, tickets/backlog/first-drain-cursor-creation-saves-pending-edits-under-the-engine-author.md, tickets/done/first-drain-cursor-creation-saves-pending-edits-under-the-engine-author.md, tickets/backlog/claim-takeover-races-the-leader-cutover-without-cas.md, tickets/done/claim-takeover-races-the-leader-cutover-without-cas.md, tickets/backlog/claim-replay-after-a-kill-mid-commit-can-duplicate-the-onboarding.md, tickets/done/claim-replay-after-a-kill-mid-commit-can-duplicate-the-onboarding.md, tickets/backlog/row-deleted-during-the-relief-wait-comes-back-after-the-relief.md, tickets/done/row-deleted-during-the-relief-wait-comes-back-after-the-relief.md, tickets/backlog/adopt-orphan-with-a-fresh-hlc-beats-the-absent-leaders-edit.md, tickets/done/adopt-orphan-with-a-fresh-hlc-beats-the-absent-leaders-edit.md, tickets/backlog/phone-with-the-clock-behind-loses-after-seeing-the-row.md, tickets/done/phone-with-the-clock-behind-loses-after-seeing-the-row.md, tickets/backlog/gateway-push-accepts-non-finite-numbers.md, tickets/done/gateway-push-accepts-non-finite-numbers.md, tickets/backlog/unit-clocks-duplicated-before-the-fix-are-never-merged.md, tickets/done/unit-clocks-duplicated-before-the-fix-are-never-merged.md, tickets/backlog/2026-12-08-lote-l23-nube-2-4.md, tickets/done/2026-12-08-lote-l23-nube-2-4.md
esfuerzo: high
cierre: cierra-sola
card: tablero-lote-l23-entrar-y-salir-de-la-cuenta-en-n612
depende: Yala/destrabe-pr-1392-prueba-cierre-sesion-grupos-2-4
---

Lote L23 del roadmap de 2.4 (`docs/roadmap/2.4/README.md`, puesto 16): entrar y salir de la cuenta en la nube sin perder ni duplicar datos. Jürgen autorizó encolar lo que pueda ir (8-dic, 06:16 Lima) y pidió que este lote vaya después de su decisión sobre el PR #1392 (ya tomada: gana el PR, que toca `CloudSessionSignOut.swift`). Mayoría de los casos inferida en lectura.

## Qué se pide (una sección por card en el PR; un PR y un cierre para todo el lote)
1. `tablero-al-entrar-en-tu-cuenta-de-la-nube-un-imp-7f16` · Al entrar en tu cuenta de la nube, un importe que cambias justo antes de reabrir puede subir con el valor viejo que trajo iCloud. Ticket `adopt-window-user-edit-uploads-the-value-the-mirror-wrote-over-it`.
2. `tablero-al-entrar-en-una-cuenta-de-la-nube-vacia-qqgj` · Al entrar en una cuenta de la nube vacía, lo que iCloud baje antes de reabrir sube a la cuenta sin que nada lo cuente. Ticket `adopt-empty-backend-exit-leaves-the-window-unmeasured`.
3. `tablero-crear-una-cuenta-nueva-en-la-nube-puede-t8vf` · Crear una cuenta nueva en la nube puede subirle los datos que iCloud ya bajó al teléfono, aunque sean de otra persona. Ticket `born-cloud-sign-up-over-mirror-imported-rows-skips-the-corpus-check`.
4. `tablero-en-la-nube-aceptar-perder-tus-cambios-cu-97j2` · En la nube, aceptar perder tus cambios cuando el aviso no pudo contarlos se lleva también lo que apuntes después. Ticket `personal-loss-without-a-count-covers-own-edits-made-after-the-notice`.
5. `tablero-la-primera-vez-que-arranca-la-nube-en-un-h9j2` · La primera vez que arranca la nube en un teléfono, un cambio tuyo a medio guardar podría no subir nunca. Ticket `first-drain-cursor-creation-saves-pending-edits-under-the-engine-author`.
6. `tablero-si-dos-telefonos-se-cruzan-en-el-servido-4fg0` · Si dos teléfonos se cruzan en el servidor en el mismo instante de la activación, el segundo puede volver a subir todos sus datos encima. Ticket `claim-takeover-races-the-leader-cutover-without-cas`.
7. `tablero-si-la-app-se-cierra-justo-despues-de-gua-zcwx` · Si la app se cierra justo después de guardar el onboarding de la nube, repetir la activación puede duplicar cuentas y categorías. Ticket `claim-replay-after-a-kill-mid-commit-can-duplicate-the-onboarding`.
8. `tablero-un-movimiento-que-borro-en-el-segundo-te-9qh4` · Un movimiento que borro en el segundo teléfono mientras el primero está callado reaparece al terminar de activar la nube. Ticket `row-deleted-during-the-relief-wait-comes-back-after-the-relief`.
9. `tablero-una-edicion-o-un-borrado-que-el-primer-t-trqe` · Una edición o un borrado que el primer teléfono aún no subió puede perder frente a la copia que subió el segundo al entrar en la cuenta. Ticket `adopt-orphan-with-a-fresh-hlc-beats-the-absent-leaders-edit`.
10. `tablero-con-la-hora-del-iphone-atrasada-tu-edici-6wpl` · Con la hora del iPhone atrasada, tu edición de un gasto que otro ya cambió se pierde en el servidor sin aviso. Ticket `phone-with-the-clock-behind-loses-after-seeing-the-row`.
11. `tablero-el-servidor-acepta-un-importe-nan-al-sub-xhs0` · El servidor acepta un importe «NaN» al subir cambios, y eso rompe la verificación de integridad de la cuenta o el grupo. Ticket `gateway-push-accepts-non-finite-numbers`.
12. `tablero-si-un-telefono-ya-tenia-dos-relojes-para-b1kn` · Si un teléfono ya tenía dos relojes para un movimiento, la app puede leer el viejo y pisar el importe bueno de una transferencia. Ticket `unit-clocks-duplicated-before-the-fix-are-never-merged`.
- Lote grande (12 cards). Si no caben todas con su prueba dentro de la sesión, prioriza las que pierden o duplican datos de la persona (1-9 y 12), deja las demás medidas en su ticket y dilo en el cierre; no las cierres a medias.
- El arreglo del gateway (card 11, NaN) va en `gateway/src/sync/routes.ts` y `gateway/src/sync/types.ts` con su prueba en `gateway/test/sync.l23-nube.test.ts`. No se despliega: lo hace Dan.
- Ningún arreglo borra ni reescribe datos de la persona sin dejar rastro: si un caso lo pide, mídelo y déjalo con opciones para Jürgen.
- Dos dispositivos: dos simuladores en la Max (permiso dado) o un arnés en pruebas unitarias; nunca con el iPhone 14.
- Hecha cuando: cada card tiene su prueba con mutante en `YalaTests/LoteL23Nube/` (o la del gateway) o queda medida con opciones en su ticket.
## Gate después del PR #1392
Esta sesión va detrás del destrabe del PR #1392 (dinero de grupos, cierre de sesión). Arranca sobre `origin/2.4`, sin esperar. Justo antes del gate, mira si el PR #1392 sigue en CI: si sigue, espera a que entre y rebasa una sola vez sobre `origin/2.4`, con el simulador apagado. Si `2.4` no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el simulador van después de ese rebase, una sola vez.
## Presupuesto de pruebas de interfaz
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.
## Reglas
- Antes de empezar: mira en `git log origin/2.4`, en los PR mergeados recientes y en las cards de done o in qa si algo de esto ya está hecho. Si lo está, no lo repitas: enlaza el PR en la card y anótalo en el cierre.
- Trabaja en un worktree propio desde `origin/2.4` (ver `ramas-base.conf`: Yala → 2.4) y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI: no esperes el merge ni te quedes a arreglar el CI (si el PR queda en rojo, lo toma el destrabe nocturno). Toma el turno de merge con `turno_merge.py`. Commits y PR van sin firma de IA.
- Pipeline serial: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.
- Simuladores: en la Mini, 1 como mucho; en la Max, hasta 2 (tienes permiso para un segundo simulador allí). Al cerrar, apaga y borra los simuladores que usaste.
- El iPhone 14 de QA NO se usa en este encargo: tiene la cuenta REAL de Jürgen con TestFlight y aquí hay grupos de por medio (en ese teléfono nunca se crea nada en Compartido ni en grupos, no se modifican datos existentes, no se cierra sesión, no se restaura ni se reinstala TestFlight). Todo va en simulador.
- El iPhone personal de Jürgen (iPhone 18 Pro Max) no se usa nunca.
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan. Si el arreglo del gateway necesita desplegarse para valer, déjalo listo en el PR y escribe en el cierre, en «Necesita de ti», qué tiene que desplegar Dan y en qué orden.
- Textos: reutiliza los que ya existen. Si hace falta uno nuevo, `BLOQUEANTE:` con el texto propuesto.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas. Lo que sea diseño de UI o de producto sin decisión de Jürgen no se inventa: se deja como propuesta con opciones en el cierre.
- Pruebas nuevas en su propia subcarpeta (la del `toca:`), cada una comprobada con su mutante (quitar el arreglo la pone en rojo).
- Tickets por archivo: cada card de este lote cierra su ticket (backlog → done) en el mismo PR. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario y en español neutro latinoamericano (si hay cambio visible, con capturas antes y después lado a lado). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- El cierre lleva las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar» (y «Lección», si aplica).
- Termina con /cerrar-total.

## Paso 0 — decisiones

> Jürgen delante (semi, 8-dic 09:40): a la pregunta con las recomendaciones contestó «Haz todo lo que recomiendes».
> Lo demás, resuelto con la recomendación propia y medido antes en el código de `origin/2.4`.

**D0 · Base** → `origin/2.4` (existe y trae el PR #1392 mergeado); PR contra `2.4`. El `CLAUDE.md` de 2.3.1 decía que 2.4
estaba borrada: ya no es verdad.

**D1 · `toca:` ampliado** (aprobado) → solo lo que pida la medida: `MigrationWorkExecutor.swift`,
`App/Logic/CloudSignOutFlowLogic.swift`, `SyncUnitClock.swift`, `gateway/src/sync/manifest.ts`,
`gateway/src/groups/manifest.ts`, `gateway/src/groups/routes.ts`, `qa/coverage/` y tests. Nadie más los tiene (turno_merge ver).

**D2 · Card 1 (edición propia en la ventana del adopt)** → si en la misma vuelta del drain el espejo cambia DESPUÉS una fila
que el backend conoce, la edición local anterior de esa fila tampoco se traduce: la fila viva ya lleva el valor del espejo, y
subirlo con HLC fresco pisa al backend. Manda el backend (el pull trae su versión). Descartada: leer el valor de la
transacción (el History no lo expone).

**D3 · Card 2 (adopt con backend vacío)** → la salida `abortedEmptyBackend` deja la marca del adopt con lista vacía y su camino
(`pinAdoptedIdentities(backendKnown: [])`): el drain no salta nada y el canario cuenta. Descartado: seguir borrando la lista.

**D4 · Card 3 (alta nacida en la nube sobre filas del espejo)** → medir primero (lo pide el ticket). Si las puertas del Welcome
no lo cortan, guarda en el alta; si lo cortan, cerrar con la medida.

**D5 · Card 4 (pérdida personal sin cifra)** → opción A, como Grupos: con el History sin leer no se ofrece perder
(`.personalCaptureUnfinished`, sin salida) y lo aceptado sin leer solo cubre «nada nuevo».

**D6 · Card 5 (cursor del primer drain)** → al crear el cursor, lo pendiente del contexto se guarda ANTES con el autor por
defecto; el cursor después, con el del motor.

**D7 · Card 6 (CAS del relevo y el cutover)** → migración SQL nueva con CAS en los dos UPDATE y su banco local con dos
sesiones; no se despliega (Dan). Si el cuerpo vivo de `migration_progress` no está en el repo, queda medida con opciones.

**D8 · Card 7 (onboarding duplicado tras un kill)** → medir si la activación vuelve a ofrecerse tras el kill; si sí, que el
plan no repita `persistOnboarding` con una marca durable por cuenta. `FullModeActivationView` lo toca también el PR abierto
del lote L22: se rebasa detrás.

**D9 · Card 8 (borrado durante la espera del relevo)** → opción B: tombstone solo en tablas de identidad propia y solo con
testigo positivo del borrado en el History (sin el autor del espejo).

**D10 · Card 9 (huérfana del adopt con HLC fresco)** → test que lo mide primero; arreglo candidato: estampar las huérfanas cuya
última versión la trajo el espejo con un HLC que pierda ante cualquier edición real.

**D11 · Card 10 (reloj atrasado)** → la recomendación era integrar sin guarda lo que baja. Medido: el reloj es UNO y `send`
(subida del snapshot, remap) conserva la guarda de 5 min; integrar una hora por delante dejaría esos caminos en deriva hasta
que la hora real alcance. Se implementa solo si se puede acotar sin ese efecto; si no, medida con opciones.

**D12 · Card 11 (NaN en el gateway)** → `validateUpsertShape` (personal y Grupos, que es la puerta común de push y de la web)
rechaza un no finito en `decimal_fixed` con error propio → 422 + canario `cloudSyncPushNonFiniteNumber`. El `CHECK` en
Postgres: recomendado, pero es SQL que despliega Dan → ticket nuevo.

**D13 · Card 12 (relojes por unidad duplicados)** → barrido único al arrancar el runtime (fusión MAX por unidad en una fila,
el resto borrado), con centinela por instalación. Descartado: fundir en los escritores (no cura lo que no se toca).

**D14 · Orden y corte** → primero lo que pierde o duplica datos (5, 12, 4, 1, 2, 9, 8, 7, 3, 6), después 11 y 10. Lo que no
quepa con su prueba con mutante queda medido con opciones en su ticket, no a medias.
