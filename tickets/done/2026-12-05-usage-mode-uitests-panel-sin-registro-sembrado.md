---
id: 2026-12-05-usage-mode-uitests-panel-sin-registro-sembrado
status: done
priority: high
area: "tests, panel"
created: 2026-12-05
updated: 2026-12-07
card: tablero-usagemodeuitests-el-panel-no-ensena-el-r-lilp
source: "gate de Tirones 2.3.1 · 2 (ciclo de la nube), contraprueba sobre origin/2.3.1"
---

# Dos casos de `UsageModeUITests` caen en `origin/2.3.1`: el Panel no enseña el registro sembrado de hoy

## Qué se midió (5-dic-2026, la Mini, simulador iPhone 17 Pro, iOS 27.2)

- `test_withRecords_keepEverything_bringsTheDataBack` (línea 96) y
  `test_startFresh_confirmsTwice_asksOnlyForTheMainAccount_andErasesTheRecords` (línea 128) caen en el control del
  arranque: «Control: el Panel no enseñó los registros sembrados». El texto «Bus», que siembra
  `-uitest-seed-today-record` un minuto antes, no aparece en 15 s.
- **Es de la base, no del PR del ciclo de la nube.** Con los cuatro ficheros de producción de ese PR devueltos a
  `HEAD` (`e3b9b9fa9f`, merge de #1334) caen los mismos dos casos, en el mismo control. El tercer caso de la clase pasa.
  Centinela a 0 en las dos corridas: nadie más usaba el simulador.
- Logs: `gate-ui.log` y `gate-ui-base.log` del scratchpad de esa sesión (no se conservan).

## Sospecha (inferida, sin medir)

#1334 («las páginas ocultas ya no recalculan al navegar», `PaginaOcultaEspera` en `PanelViewModel`) es el último
cambio del Panel de la base. Si el Panel se da por oculto mientras arranca, la recarga que trae el registro sembrado se
aplaza hasta un `reloadOnAppearIfStale` que en esta prueba no llega. Comprobar primero esto: correr la clase en el
commit anterior a #1334.

## Por qué importa

El CI del PR no corre interfaz, así que este rojo solo lo ve el gate de quien toque algo que dispare esta clase, y la
nocturna. Si la sospecha es buena, también lo vería una persona: el Panel sin el registro que acaba de entrar.

## Cerrado (7-dic-2026, lote «Pruebas de interfaz en rojo en 2.3.1»)

**Los tres casos pasan hoy en 2.3.1**, a la primera y sin repetir: corrida de UI del CI sobre `c2f11d70c` (run
47738920222, tanda 3, 6-dic). No se bisecó contra el PR de páginas ocultas: ya no hay rojo que bisecar. Entre el rojo
(`17e5f0c`) y hoy entraron varios cambios del Panel (las páginas ocultas que faltaban, «widgets y Spotlight esperan al
Panel», tirones 7 y 8); el que lo arregló no está aislado. `PanelViewModel` no se tocó en este lote.
