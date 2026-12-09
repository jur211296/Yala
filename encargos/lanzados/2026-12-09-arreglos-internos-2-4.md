Yala
# Arreglos internos: guía del repo, regla de pruebas, CI en sombra y opción de depuración
---
toca: CLAUDE.md, .claude/rules/testing.md, .claude/commands/cerrar.md, .claude/workflows/full-review.js, .github/workflows/ci-sombra.yml, Yala/App/AppBootstrapper.swift, YalaTests/LoteArreglosInternos/, tickets/backlog/ci-workflow-cites-missing-testing-strategy.md, tickets/done/ci-workflow-cites-missing-testing-strategy.md, tickets/backlog/2026-12-08-arreglos-internos-2-4.md, tickets/done/2026-12-08-arreglos-internos-2-4.md
esfuerzo: medium
cierre: cierra-sola
card: tablero-lote-arreglos-internos-2-4-guia-del-repo-a0iz
---

Lote chico de 2.4 (4 piezas, un PR), sin ningún cambio visible para quien usa Yala. Son hallazgos de cierres recientes. Jürgen autorizó encolarlo hoy (8-dic, Lima). Parte de `origin/2.4`; no depende de ningún otro PR. Rebasa una sola vez sobre `origin/2.4` justo antes de abrir tu PR, sin esperar el CI ni el merge de nadie.

## 1. CLAUDE.md dice que la rama 2.4 se borró
Card `tablero-claude-md-dice-que-la-rama-2-4-se-borro-ihqe`. `CLAUDE.md` (línea ~112) dice que `2.4` se borró el 6-dic y que todo lote, también los de 2.4, parte de `origin/2.3.1` y abre PR contra `2.3.1`. No es cierto: `2.4` existe (`git ls-remote`), `ramas-base.conf` manda Yala → 2.4 y los lotes 2.4 del 7 y 8 de diciembre se mergean ahí (por ejemplo el PR #1395 lo anotó). Corrige ese párrafo y cualquier otra línea de `CLAUDE.md` que lo contradiga (por ejemplo la tabla de dónde se commitea, ~línea 95-105), escribiendo solo lo que verifiques en el repo y en GitHub (ramas, rulesets, `ramas-base.conf`). Si no sabes qué decidió Jürgen sobre `2.3.1` frente a `2.4` para algún caso, no lo inventes: déjalo como está y anótalo como pregunta en el cierre.

## 2. Regla de pruebas que cita un documento que no existe
Card `tablero-el-workflow-del-ci-remite-tres-veces-a-t-vfr7`. Ticket `tickets/backlog/ci-workflow-cites-missing-testing-strategy.md` → done. `TESTING-STRATEGY.md` no está en el repo. Las tres citas de `qa.yml` ya se fueron el 10-oct (lo dice el ticket); falta el barrido de las citas sin ruta en `.claude/rules/testing.md`, `.claude/commands/cerrar.md` y `.claude/workflows/full-review.js` («Lista Negra de TESTING-STRATEGY.md»). Localízalas con `git grep TESTING-STRATEGY -- .claude`, que apunten a lo que hoy cumple ese papel (la cuarentena de pruebas inestables que ya cita `testing.md`) y escribe en el ticket qué vía elegiste y por qué. Las citas en comentarios de código Swift o en `docs/` quedan fuera: lístalas en el cierre.

## 3. El CI en sombra no corre desde el 30-sep
Card `tablero-el-ci-en-sombra-no-corre-desde-el-30-sep-pjuv`. `.github/workflows/ci-sombra.yml` solo tiene `workflow_dispatch` y su última corrida fue el 30-sep sobre `2.1`. INTERROGAR ANTES DE CONSTRUIR: el plan de CI propio de casa (`~/Claude/casa/docs/ci-propio-yala.md`, fase 5) dice «Aparcada el 30-sep (ADR-054): montado y medido, no compensa en público», y en la Mini no se ve el usuario `ci` del runner. Es decir, probablemente no corre porque se aparcó a propósito, no porque esté roto.
- Confirma la causa (historial de Actions con `gh run list --workflow ci-sombra.yml`, el plan de casa y el estado del runner, solo lectura).
- Si se confirma que está aparcado: NO lo reengances a `schedule`, `push` ni `pull_request` (con el repo público, un runner propio enganchado a PR correría código de cualquiera en la Mini) y no toques el runner ni el usuario `ci`. Deja escrito en la cabecera del propio workflow que está aparcado desde el 30-sep por ADR-054 y qué haría falta para reactivarlo. En el cierre, propuesta con opciones para Jürgen (dejarlo aparcado y documentado, o borrarlo) y tu recomendación.
- Si encuentras una decisión posterior que pide que corra solo, `BLOQUEANTE:` con lo que viste; no lo actives por tu cuenta.

## 4. La opción de depuración que purga el historial corre sin mirar su interruptor
Card `tablero-la-opcion-de-depuracion-que-purga-el-his-bxpc`. En `Yala/App/AppBootstrapper.swift` (~línea 883-897, solo `#if DEBUG`), el argumento `-spike-s2-purge-history` llama a `CloudSyncEngine().purgeHistoryOnce` y el comentario dice que «NO depende de `syncRuntimeEnabled`». Que respete su interruptor: sin el interruptor encendido no purga nada y deja una línea de log que lo dice. Identifica cuál es el interruptor correcto leyendo el código (el de sincronización u otro que gobierne la purga) y escribe en el PR por qué es ese. Si cambiar esto le quita al spike lo que medía y eso es una decisión de Jürgen, no lo inventes: propuesta con opciones en el cierre. Saca la decisión a una función pura chica dentro del mismo archivo para poder probarla, con prueba con mutante en `YalaTests/LoteArreglosInternos/`. El producto en Release no cambia.

Ticket del lote: `tickets/backlog/2026-12-08-arreglos-internos-2-4.md` → done, con las cards de las piezas 1, 3 y 4 enlazadas.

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
- Tienes permiso para el iPhone 14 de QA por DeviceMCP (candado de flota: si está ocupado, sigue con el simulador). El iPhone 14 tiene la cuenta REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error.
- El iPhone personal de Jürgen (iPhone 18 Pro Max) no se usa nunca.
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- REGLA PREGUNTAR, NO SALTAR: no te saltes pasos ni inventes credenciales, permisos o decisiones de seguridad. Lo menor y reversible lo decides tú y lo anotas. Lo que sea diseño de UI o de producto sin decisión de Jürgen no se inventa: se deja como propuesta con opciones en el cierre.
- Pruebas nuevas en su propia subcarpeta (la del `toca:`), cada una comprobada con su mutante (quitar el arreglo la pone en rojo).
- Tickets por archivo: cada card de este lote cierra su ticket (backlog → done) en el mismo PR. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario y en español neutro latinoamericano (si hay cambio visible, con capturas antes y después lado a lado). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- El cierre lleva las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar» (y «Lección», si aplica).
- Termina con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · Base del lote** → `origin/2.4`, rama reapuntada antes del primer cambio.
Por qué: el encargo lo pide y todos los PR del 7 y 8-dic van a `2.4`. Medido: `ramas-base.conf` dice `Yala 2.3.1` (no 2.4, como afirma el encargo), por eso la rama nació de `2.3.1`. Alternativa descartada: `2.3.1`, que ya solo recibe lo de la build 2.3.1.

**D2 · Pieza 1, alcance en CLAUDE.md** → se corrige solo el párrafo «Ramas desde el 4-dic» con lo medido (2.4 existe desde el 7-dic, recibe los lotes 2.4, `ramas-base.conf` sigue en 2.3.1). La tabla «Dónde se commitea» (commit directo del árbol principal en `2.3.1`) no se toca: no hay decisión escrita de Jürgen y queda como pregunta en el cierre. `docs/FLUJO-RAMAS-Y-HOTFIX.md` dice lo mismo que el párrafo viejo, pero está fuera del `toca:`: se lista.

**D3 · Pieza 2, destino de las citas** → vía «apuntar a lo que hoy cumple ese papel», no traer el documento: `cerrar.md` remite a `CLAUDE.md` «Corrección de errores» + `disk-report.sh`; `full-review.js` exige dueño y fecha (cuarentena `qa/cuarentena.json` o ticket citado), que es la regla vigente de `testing.md`. `testing.md:74` ya es una mención histórica correcta: no se toca.

**D4 · Pieza 3** → aparcado confirmado (última corrida 30-sep, 0 runners registrados en GitHub, sin usuario `ci` en Mini ni Max, plan de casa fase 5 «Aparcada el 30-sep (ADR-054)», ninguna decisión posterior lo reactiva). Solo se anota en la cabecera del workflow. Recomendación en el cierre: dejarlo aparcado y documentado.

**D5 · Pieza 4, interruptor** → `CloudSyncFlags.historyPurgeEnabled`, no `syncRuntimeEnabled`.
Por qué: es el que gobierna la purga en producción (`CloudSyncRuntime`, paso 6) y está en `false` desde el 17-nov porque una purga dejó vacío un almacén al volver a iCloud; `syncRuntimeEnabled` está siempre en `true` y no frenaría nada. No quita nada que se estuviera midiendo: el veredicto del spike S2 es del 8-jul y desde el 26-sep el spike ya salía `purged=0` en `.icloud`. No hace falta decisión de Jürgen.

**D6 · Prueba de la pieza 4** → función pura `SpikeS2PurgeGate.decide(arguments:historyPurgeEnabled:)` dentro de `#if DEBUG` en `AppBootstrapper.swift`; prueba en `YalaTests/LoteArreglosInternos/`, envuelta en `#if DEBUG`, con mutante.

**D7 · Ticket del lote** → `tickets/backlog/2026-12-08-arreglos-internos-2-4.md` no existe: se crea directamente en `tickets/done/`.
