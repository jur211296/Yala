---
id: 2026-12-08-arreglos-internos-2-4
status: done
priority: low
area: "process, ci, cloud-sync"
created: 2026-12-08
updated: 2026-12-09
card: tablero-lote-arreglos-internos-2-4-guia-del-repo-a0iz
source: "encargo del 8-dic-2026 (Jürgen autorizó encolarlo), hallazgos de cierres recientes"
---

# Arreglos internos 2.4: guía del repo, regla de pruebas, CI en sombra y opción de depuración

Cuatro piezas en un PR contra `2.4`, sin ningún cambio visible para quien usa Yala.

| # | Qué | Card | Estado |
|---|-----|------|--------|
| 1 | `CLAUDE.md` decía que la rama `2.4` se borró | `tablero-claude-md-dice-que-la-rama-2-4-se-borro-ihqe` | hecho |
| 2 | Citas a `TESTING-STRATEGY.md`, que no existe | `tablero-el-workflow-del-ci-remite-tres-veces-a-t-vfr7` (ticket `ci-workflow-cites-missing-testing-strategy`) | hecho |
| 3 | El CI en sombra no corre desde el 30-sep | `tablero-el-ci-en-sombra-no-corre-desde-el-30-sep-pjuv` | documentado como aparcado |
| 4 | `-spike-s2-purge-history` purgaba sin mirar su interruptor | `tablero-la-opcion-de-depuracion-que-purga-el-his-bxpc` | hecho |

## 1. La rama 2.4

Medido el 9-dic: `2.4` existe (`git ls-remote`), tiene su ruleset («2.4 exige tests, coverage-index y gateway»),
contiene todo `2.3.1` y recibe todos los PR de lotes 2.4 desde el 7-dic. `~/.claude/scripts/ramas-base.conf` sigue
en `Yala 2.3.1` (el encargo decía lo contrario): por eso la rama de un encargo nace de `2.3.1` y hay que reapuntarla.
Se corrigió el párrafo «Ramas desde el 4-dic» de `CLAUDE.md`. Queda sin tocar, como pregunta para Jürgen, la tabla
«Dónde se commitea» (commit directo del árbol principal en `2.3.1`; hoy `~/Yala` está en `2.4`).
`docs/FLUJO-RAMAS-Y-HOTFIX.md` repite lo viejo y está fuera de este lote.

## 2. TESTING-STRATEGY.md

Ver su ticket. Las dos citas de `.claude/` apuntan ahora a lo vigente (lección del disco en `CLAUDE.md`; cuarentena
`qa/cuarentena.json` para lo deshabilitado).

## 3. CI en sombra

Causa confirmada: aparcado a propósito el 30-sep por ADR-054 de casa (plan `ci-propio-yala.md`, fase 5). Última corrida
el 30-sep sobre `2.1`; GitHub no tiene runners propios registrados; no existe el usuario `ci` ni en la Mini ni en la
Max. Ninguna decisión posterior pide que corra. Se escribió en la cabecera de `.github/workflows/ci-sombra.yml` que
está aparcado y qué haría falta para reactivarlo, sin engancharlo a ningún disparador.

## 4. Spike S2 de purga

El interruptor correcto es `CloudSyncFlags.historyPurgeEnabled`: gobierna la purga en producción
(`CloudSyncRuntime`, paso 6) y está apagado desde el 17-nov porque una purga dejó vacío el almacén al volver a iCloud.
`syncRuntimeEnabled` está siempre encendido y no frenaría nada. La decisión sale a `SpikeS2PurgeGate.decide`
(DEBUG, en `AppBootstrapper.swift`); con el interruptor apagado no purga y deja la línea de log
«-spike-s2-purge-history ignorado». No quita nada que se midiera: el veredicto del spike es del 8-jul y desde el
26-sep ya salía `purged=0` en `.icloud`. Release no cambia (todo dentro de `#if DEBUG`).
Prueba: `YalaTests/LoteArreglosInternos/SpikeS2PurgeGateTests`, con mutante.
