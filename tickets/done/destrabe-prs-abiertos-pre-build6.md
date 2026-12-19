---
id: destrabe-prs-abiertos-pre-build6
status: done
priority: high
area: release
created: 2026-12-18
updated: 2026-12-18
card: YAL-610
source: encargo 2026-12-18-destrabe-prs-abiertos-pre-build6 (cadena de cierre de 2.4, paso 1 de 3)
---
# Destrabe de los PR abiertos de 2.4 antes del barrido QA y la build 6

Medido el 18-dic-2026 a las 20:00 (Lima) sobre `origin/2.4` = `60b6fce52` (merge del PR de la revisión del
paywall). Al cerrar, `origin/2.4` seguía en `60b6fce52`: ninguno de los seis había mergeado todavía.

## Tabla por PR

| PR | Qué es | Rojo | Qué se hizo | Estado al cerrar |
|---|---|---|---|---|
| [#1584](https://github.com/jur211296/Yala/pull/1584) | La subida se frena si la build sale sin Sentry; la Max recupera su configuración | Falso: «Unit tests (build)» cancelado a los 15:00 justos sin runner asignado → `tests` dice «abandoned» | Rama puesta al día con la base (`gh pr update-branch`, merge sin rebase) → corrida nueva | CI en marcha, auto-merge activo |
| [#1588](https://github.com/jur211296/Yala/pull/1588) | Conciliador en tarjeta: el vacío y el aviso de páginas dicen «ciclo» | Falso, de la base: 27 pruebas web de paridad con «401 sin_sesion». El PR no toca `webapp/`; eran las pruebas con hora fija del 18-dic que caducaban a las 16:00 UTC, ya arregladas en la base por `e30e5b684` (11:29 Lima, después de la corrida del PR). Tandas 2 y 3 de unitarias, canceladas sin runner | Rama puesta al día con la base → la corrida nueva lleva el arreglo | CI en marcha, auto-merge activo |
| [#1591](https://github.com/jur211296/Yala/pull/1591) | Ahorro hacia metas y necesidad puesta a mano: iPhone y web cuentan igual | Falso: «Unit tests (tanda 2)» cancelada a los 15:00 sin runner | Rama puesta al día con la base → corrida nueva | CI en marcha, auto-merge activo |
| [#1594](https://github.com/jur211296/Yala/pull/1594) | Cuotas iOS: adelantar cuotas de una compra con tarjeta | Ninguno: CI en marcha desde su apertura | Nada | CI en marcha, auto-merge activo |
| [#1595](https://github.com/jur211296/Yala/pull/1595) | Bandeja: «Seleccionar todo» mira los borradores visibles | Ninguno: CI en marcha | Nada | CI en marcha, auto-merge activo |
| [#1596](https://github.com/jur211296/Yala/pull/1596) | Cuotas web: adelantar cuotas de una compra con tarjeta | Ninguno: CI en marcha; su job `webapp` ya pasó sobre la base de hoy (prueba de que la base está verde en web) | Nada | CI en marcha, auto-merge activo |

Los seis son `MERGEABLE`, sin conflicto con la base. Ninguno cambió de alcance, ninguno se cerró y ninguna prueba se saltó.
No hubo arreglos de código: no hizo falta compilar iOS ni correr pruebas locales.

## Para el barrido que viene detrás

- Lo que queda en juego es el CI de esos seis PR. Antes de barrer, mira `gh pr list -R jur211296/Yala --state open --base 2.4`:
  lo que siga abierto no está en 2.4 todavía.
- Si alguna corrida vuelve a acabar con jobs `CANCELLED` sin runner, es la misma cola, no el PR: relanza con
  `gh pr update-branch <n>` (un `gh run rerun` reusa el commit de merge viejo).

## Saltado o asumido sin preguntar

- Se usó `gh pr update-branch` también en #1584 y #1591, que solo pedían re-run: la base avanzó 35 PR y el rerun
  habría probado un merge viejo.

## Lección

- Un job que acaba `CANCELLED` a los 15:00 exactos con `runner_name` vacío nunca corrió: es la cola de runners
  `xcode-27`, no el PR. Tres de tres rojos de hoy eran eso, más uno de la base ya arreglado.
