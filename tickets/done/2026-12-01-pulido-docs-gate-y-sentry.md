---
id: 2026-12-01-pulido-docs-gate-y-sentry
status: done
priority: low
area: "testing, gate, gráficas, sentry"
version: "2.3"
created: 2026-12-01
updated: 2026-12-01
source: "Jürgen, 1-dic 9:53: «encola el pulido chico»"
---

# Pulido chico: teclado, comentario, mes en inglés, rojos en el sello y Sentry

Cinco arreglos pequeños en un solo PR. Cada uno tiene su card en el tablero.

## 1. Regla del teclado del simulador (`.claude/rules/testing.md`)

Mandaba cerrar el teclado «con un arrastre hacia abajo y `app.keyboards.count == 0`» y citaba una prueba que ya no
existe. Ninguna prueba de hoy arrastra: Nuevo registro y Nuevo gasto son hojas, y ahí ese arrastre pregunta
«¿Descartar?». Ahora dice cómo lo hacen las pruebas recientes: tocar un texto que no es control tras
`waitForSettledLayout` y esperar `keyboards.firstMatch.waitForNonExistence`, con sus moldes.

## 2. Comentario de los gastos de ejemplo (`Yala/Seed/DevSeedDrafts.swift`)

Decía «notas fijas (no localizadas)». El PR que pone esos gastos en el idioma de la app las cambió a textos
localizados; el comentario ahora dice eso. Solo el comentario.

## 3. El mes de las gráficas en inglés

En inglés el eje y el globo por meses decían «oct 2024». Ahora «Oct 2024»; los demás idiomas siguen en minúscula.
La regla vive en `SmartAxisHelper.chartDateCased` y la usan el eje (`SmartAxisHelper.formatAxisLabel`, compartido por
seis gráficas) y el globo de Tendencias por meses (`TrendChartView.monthLabel`). Test:
`YalaTests/PulidoDocsGateYSentry/MesDelGraficoEnInglesTests`.

Fuera de alcance: la línea «dec 1, 2024 → today» bajo la gráfica y el globo por días siguen en minúscula en inglés
(`PanelTrendSummaryLogic.shortDate`).

## 4. Rojos de interfaz en el sello del gate (`qa/scripts/verificado-en-commit.sh`)

`sellar --rojos-interfaz N` deja en la línea `Verificado:` los rojos que salieron en la corrida de interfaz y se
arreglaron antes de sellar: `interfaz 6 clases (2 rojos arreglados)`. Con 0 o sin la opción, la línea no cambia.

Pendiente, fuera de este PR: que el paso 6 de `.claude/commands/gate.md` pase la opción, y su caso en
`qa/scripts/verificado-en-commit-test.sh`.

## 5. Sentry: asociar commits a la release (`scripts/sentry-subir-dsym.sh`)

No era el worktree. El repo de la Mini es un clon parcial sin árboles (`partialclonefilter=tree:0`): git los baja a
demanda y la librería de git de sentry-cli no, así que abortaba con «object not found», también en el árbol principal
de la Mini. El script ahora trae antes, de una vez, los objetos que faltan en los últimos 200 commits (solo si el repo
es clon parcial). Probado desde un worktree de la Mini sobre `origin/1.0`: el script viejo falla y el nuevo trae 3
objetos y asocia los commits (68 s). En la Max, clon completo, no hace nada.
