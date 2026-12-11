---
id: 2026-12-11-pruebas-rapidas-reusan-compilacion
status: done
priority: medium
area: "qa, tooling"
created: 2026-12-11
updated: 2026-12-11
card: tablero-pruebas-filtradas-que-reusan-la-compilac-s6no
source: "decisión de Jürgen del 11-dic (compilar una vez y reusar)"
---

# Pruebas filtradas que reusan la compilación

Cada sesión armaba a mano las corridas filtradas y casi siempre recompilaba. Medido en una semana de transcripts:
7,5 min de media recompilando frente a 1,9 min reusando, en 281 corridas.

## Hecho cuando

Hay un script que compila una vez y corre las pruebas filtradas sobre esa compilación, recompila solo si cambió el
código, nunca corre un binario viejo tras un build roto y tiene banco con mutantes.

## Resolución (2026-12-11)

`qa/scripts/pruebas-rapidas.sh` (`compilar`, `probar`, `estado`, `apagar`) con su banco
`qa/scripts/pruebas-rapidas-test.sh` (42 comprobaciones, 16 mutantes, los 16 en rojo). Regla nueva arriba de las de
XCUITest en `.claude/rules/testing.md`.

Medido en la Mini con `BulkApproveRoutingLogicTests`: compilar en frío solo `YalaTests` tarda 18 min 32 s (una vez
por worktree); reusando, la corrida pura dura 16–24 s. Con el derived data ya caliente, `xcodebuild test` recompilando
tarda 31 s sin cambios y 83 s con un cambio en un `.swift`; el script, con el mismo cambio, 2 min 21 s, porque apaga el
simulador para compilar (pipeline serial) y lo vuelve a encender. El ahorro está en no compilar en frío por corrida, no
en el incremental caliente.

Pendiente opcional: el banco no está como paso de `.github/workflows/qa.yml` (fuera del alcance del encargo).
