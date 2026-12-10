---
id: 2026-12-09-destrabe-diario
status: done
priority: medium
area: ci
created: 2026-12-09
updated: 2026-12-09
source: encargo destrabe-diario-2026-12-09 (rutina del destrabe diario de noche)
card: tablero-destrabe-diario-9-dic-pr-de-2-4-en-rojo-nkzf
---

# Destrabe diario del 9-dic: PR de 2.4 en rojo (guía de Yala IA, Live Activities y lo borrado en el segundo teléfono)

## Qué cambia para quien usa la app

La guía «Cómo pedirle cosas a Yala IA» en portugués de Portugal trata de «tu», como el resto de la app. Lo demás solo
deja entrar en 2.4 dos PR que ya estaban hechos.

## Por PR

| PR | Rojo | Qué se hizo |
|---|---|---|
| Live Activities 2.4 (1409) | Falso: la tanda 2 de pruebas unitarias se canceló a los 15 min y el gate dijo «abandoned», sin prueba fallida | Rebase sobre `origin/2.4` (19 commits detrás), sin conflictos; empujado con auto-merge activo |
| Nube, opción B (1410) | Falso (tres tandas «abandoned»), pero no se reactivó | Sus tres commits van, con el mismo parche (`git cherry`), dentro del PR de la opción C (1418). Reactivarlo dejaría al 1418 en conflicto. Cerrarlo lo decide Jürgen |
| Tutoriales 2.4 parte 3, guía de Yala IA (1404) | Real: `IdiomasSinMezclasTests.europeanPortuguese_speaksWithTu` | `pt-PT.lproj/ComoPedir24.strings` pasa entero al «tu»: «Toca», «Podes … experimenta», «diz quando», «a tua conta», «as tuas despesas», «se disseres». Prueba en local; rebase sobre `origin/2.4` y empujado |

Al arrancar (22:55 Lima) los PR 1416 y 1417 ya habían entrado solos; el 1418 y el 1420 tenían el CI en curso, sin rojo.

## Decisiones

Con su porqué, en el Paso 0 del encargo (`encargos/lanzados/2026-12-09-destrabe-diario-2026-12-09.md`). La que más
pesa: en pt-PT se corrigió el fichero entero y no solo lo que caza la regex del test, porque «a sua conta», «diga» y
«se disser» eran el mismo trato formal y dejarlos mezclaba los dos en la misma hoja.
