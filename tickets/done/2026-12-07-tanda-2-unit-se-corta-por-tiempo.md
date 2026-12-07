---
id: 2026-12-07-tanda-2-unit-se-corta-por-tiempo
status: done
priority: high
area: "CI, pruebas"
created: 2026-12-07
updated: 2026-12-07
card: tablero-pr-de-pruebas-inestables-del-ci-de-2-3-1-kbbo
source: "encargo 2026-12-07-destrabe-pr-pruebas-inestables-2-3-1"
---

# La tanda 2 de unit «se cortaba por tiempo»: en realidad nunca consiguió máquina

**Qué se creía:** el PR de las pruebas inestables de 2.3.1 (#1365) tenía la tanda 2 de unit tests cancelada a los
~16 min dos veces seguidas. La sospecha era que una de las pruebas que el PR cambió esperaba sin salir, o que la tanda
había quedado más pesada que su tope.

**Qué pasaba de verdad (medido en la API de GitHub, run 47820456963):** ninguna prueba llegó a correr. Los dos jobs
cancelados no tienen pasos, ni runner, ni log (la API devuelve `BlobNotFound`). Su única anotación es la misma:

> The job was not acquired by Runner of type hosted even after multiple attempts

| Intento | Job cancelado | En cola | Causa |
|---|---|---|---|
| 1 | `Unit tests (build)`, no la tanda 2 | 12:28:47 → 12:43:48 (15 min) | sin máquina `xcode-27` |
| 2 | `Unit tests (tanda 2)` | 14:29:42 → 14:45:19 (15,6 min) | sin máquina `xcode-27` |

Los ~16 min no eran el tope del job (75 min) ni el del paso de pruebas (40 min): son lo que GitHub espera a que
alguna máquina del grupo `xcode-27` acepte el job antes de rendirse. A las 16:40 UTC había **un** job de macOS
corriendo en todo el repo y siete en cola, con githubstatus en «All Systems Operational».

**La tanda no está descompensada ni colgada (medido en la Max, 7-dic, mismo reparto que el CI con
`ci-unit-tandas.sh 2 3`, `-parallel-testing-enabled NO`):**

- 6 036 pruebas en 757 suites, todas verdes, en 294 s de pruebas (341 s de reloj). El tope del paso es 40 min: la
  tanda usa un 14 %.
- Las dos suites del PR que caen en la tanda 2: `GroupsSyncClientTests` 3,9 s y `EsperaConTopeTests` 0,1 s.
- Las otras dos suites cambiadas (`PanelVueltaSinRecalcularTests` en la tanda 1 y `FotoWidgetPorEtapasTests` en la 3)
  ya pasaron en el CI en el intento 2.

**Lo hecho:** nada en las pruebas, ni en `qa/cuarentena.json`, ni en los topes de `.github/workflows/qa.yml`: no hay
prueba que arreglar ni tanda que repartir. Se relanzaron solo los jobs fallidos del run (intento 3), que reusan el
build verde del intento 2 y solo piden una máquina para la tanda 2.

**Si vuelve a pasar:** antes de leer el log de una tanda «cortada», mira la anotación del job
(`gh api repos/jur211296/Yala/check-runs/<job>/annotations`). Si dice «was not acquired», es la cola de máquinas,
no el código, y un reintento de los jobs fallidos (`gh run rerun <run> --failed`) basta. El relanzado automático de
esos jobs ya está en curso en otro PR (#1366, «CI de 2.3.1: relanzar los jobs que GitHub no asigna»); este ticket no
lo duplica.
