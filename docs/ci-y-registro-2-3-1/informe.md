# CI y registro de 2.3.1 — informe (7-dic-2026)

Lote de cierre de 2.3.1 con cuatro arreglos chicos del CI y del registro de errores. Todo lo que dice este
informe está medido en la Mini el 7-dic contra la API de GitHub y el git de `origin/2.3.1`; lo inferido se dice.

## 1. Jobs macOS que GitHub no llegó a asignar

**Antes.** Un job `xcode-27` que GitHub no asignaba a ningún runner moría sin pasos, `tests` salía rojo y el
auto-merge se paraba hasta que alguien lo relanzaba a mano.

**Medido.** En los tres casos del 1 al 3-dic (runs 46667519975, 46699110284 y 47129691738, intento 1) el job sale
`cancelled` —no `failure`, como decía la card—, con 0 pasos, `runner_id` 0, `runner_name` vacío y en su check run
la anotación «The job was not acquired by Runner of type hosted even after multiple attempts». El run sale
`failure` porque `tests` lo hereda. Solo `tests` y `aviso` dependen de los jobs macOS (`needs` de `qa.yml`).

**Después.** `.github/workflows/relanzar-no-adquiridos.yml` dispara cuando QA termina en `failure` y llama a
`qa/scripts/relanzar-no-adquiridos.py`, que relanza solo si se cumplen todas:

- el run es de un PR o de un push (la nocturna y un lanzamiento a mano, no);
- es el primer intento (una sola vez);
- algún job tiene a la vez 0 pasos, ningún runner y esa anotación;
- el commit sigue siendo el vigente (relanzar un commit viejo de un PR cancelaría el run del commit nuevo).

Si el resto del rojo es solo de `tests`/`aviso`, relanza los fallidos del run (lo que se hacía a mano). Si hay
otro rojo de verdad y un único job no adquirido, relanza solo ese job y el rojo real sigue rojo. Con varios no
adquiridos y un rojo real no hace nada y lo dice.

**Probado.** Banco `qa/scripts/relanzar-no-adquiridos-test.sh`, 33 casos en verde, en `coverage-index` (y por
eso en el `/gate`). Contra la API real, en seco: el run del 3-dic con sus datos del intento 1 decide «relanzar
los fallidos»; el run del 2-dic que cita la card (46975431507) decide «no», porque la rama ya tiene otro commit.

**Límite.** `workflow_run` solo dispara con el fichero de la rama por defecto: empieza a actuar cuando el PR
entra en `2.3.1`, no en su propio CI. La primera prueba de verdad será el próximo job no adquirido.

## 2. El índice de tickets en `coverage-index`

**Antes.** La card pedía que un PR que mueve un ticket sin tocar `docs/TICKETS.md` saliera en rojo.

**Medido.** Esa premisa ya no aplica: desde el 4-dic el índice se genera (`docs/TICKETS-INDEX.md`), está en
`.gitignore` y `docs/TICKETS.md` no tiene filas. Mover el fichero del ticket es todo el acto. Lo que sí puede
salir mal al moverlo es dejarlo en dos carpetas: pasó con `2026-12-04-barrido-qa-2-3-1-antes-primer-testflight`,
que estuvo en dos carpetas de estado durante 16 commits seguidos de `2.3.1` el 4-dic (barrido de 859 commits
en 60 días; es el único caso).

**Después.** `scripts/indice_tickets.py --comprobar` sale en rojo si un mismo id está en dos carpetas de estado
y dice cuáles. `coverage-index` corre esa comprobación y el banco del generador (22 casos, 6 nuevos). Como el
`/gate` lee los pasos de ese job, entran solos en el gate.

## 3. Choques del índice de memoria

**Medido** con `docs/ci-y-registro-2-3-1/medir_choques_memoria.py` (clon temporal, `git merge-tree`): de los 216
PR mergeados en `2.3.1` en 14 días, 91 añadieron notas de memoria (107 notas). Con el generador de hoy, 48 pares
estuvieron abiertos a la vez y **2 chocarían** en un subíndice (`indice_medir_y_entregar.md`), los dos con el mismo
PR. Es un 4 % de los pares, uno por semana. Detalle: `choques-memoria-2026-12-07.json`.

**Decisión.** No compensa un cambio (driver de merge o índice ignorado): queda medido y sin ticket nuevo. Si un
día pasa a varios por semana, se repite la medición con el mismo script.

## 4. Sentry y los cierres forzados del QA

**Medido.** El PR «Sentry sin costo de fluidez» (mergeado el 6-dic, 17:30) apagó `enableWatchdogTerminationTracking`
en todas las builds, TestFlight y App Store incluidas, por decisión de Jürgen («prefiero que la aplicación fluya
bien»). La build 4 de 2.3.1 en TestFlight (subida mergeada el 7-dic) ya lo lleva. Los 7 eventos de YALA-IOS-B del
6-dic eran de la build 2. Lo fija `YalaTests/SentryFluidez/SentryFluidezTests.swift`.

**Decisión (sin consultar).** No hace falta código ni test nuevo: desde la build 4, un cierre forzado del QA ya
no llega a Sentry como «cierre por memoria», porque ningún cierre lo hace. No se toca la configuración del
proyecto en Sentry ni hay despliegue.

**Cómo se lee en cada barrido.**
- Un `WatchdogTermination` nuevo con release 2.3.1 (4) o posterior **no debería existir**: si aparece, el SDK lo
  volvió a encender (subida de versión del SDK o cambio en `ErrorReportingService.configure`) y es un hallazgo.
- Los de builds anteriores (2.3.1 (2) y antes) son historia: se cruzan con los cierres de las sesiones de QA y no
  abren trabajo.
- «Aviso de memoria baja» (YALA-IOS-1G) es otra cosa: lo manda la propia app cuando iOS avisa de memoria baja,
  no un cierre forzado. Sigue activo y es señal real del aparato, aunque sea el iPhone de QA.

**Coste aceptado (de la decisión del 6-dic, no de este lote).** Un cierre por memoria de verdad en TestFlight o
en la App Store tampoco llega a Sentry.
