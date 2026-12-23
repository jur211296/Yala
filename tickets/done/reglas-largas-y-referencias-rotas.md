---
id: reglas-largas-y-referencias-rotas
status: done
priority: medium
area: "docs, rules"
created: 2026-12-22
updated: 2026-12-22
card: YAL-701
source: "limpieza de instrucciones de Yala (PR #1644)"
---

# Las dos reglas más largas llegan enteras, y las referencias rotas apuntan a algo que existe

`swiftdata-cloudkit.md` (368 KB) y `swiftui-ds.md` (169 KB) llegaban cortadas: Claude Code entrega los primeros
150.000 caracteres de cada regla. En la Mini se cortaron 232 de 240 cargas de la primera y 349 de 374 de la segunda.

## Qué se hizo

- Las dos quedan como índice, con sus rutas de siempre. El texto vive en `.claude/rules/datos-y-nube/` (7 partes, la
  mayor de 86.000 caracteres) y `.claude/rules/diseno/` (7 partes).
- `python3 scripts/reglas_partidas.py` genera los índices y comprueba tope, rutas y que cada archivo que una regla nombra active
  su parte. Lo corre `/higiene`.
- No se perdió contenido: 1.941 líneas con texto antes y después en datos, 1.341 en diseño. Solo cambian seis
  «arriba/abajo» que ahora nombran la parte.
- Las citas a documentos inexistentes apuntan a su reemplazo o se quitaron.

## Referencias que quedan, con su motivo

| Qué | Dónde | Motivo |
|---|---|---|
| Tickets que cambiaron de carpeta y `QA-SCENARIOS.md` | `qa/coverage/*.json` | El validador no deja editar el archivo de un área |
| `qa/coverage-index.json` | `docs/audit/`, `docs/qa/conciliacion-prs-2-3/`, `docs/merge-2-1-en-2-2.md`, `qa/cobertura.py`, `qa/manifest.json` y sus bancos | Registro de su fecha, o código que aún lee el formato viejo |
| `MODO-NUBE-ARQUITECTURA`, `inv-*`, `gap-*`, guiones y `BRIEF-*` | `docs/modo-nube/`, comentarios del código | Notas del vault que nunca se versionaron; lo dice `docs/modo-nube/README.md` |
| `MAP-*`, `ESC-*`, `VER-*`, `CRITICO-*` | `docs/modo-nube/MODO-NUBE-AUDITORIA-ESCENARIOS.md` | Vivían en una carpeta temporal; el documento lo dice |
| `TESTING-STRATEGY.md`, `UI-PATTERNS.md` | `testing.md`, `docs/verificacion/`, `docs/audit/`, decisión de 2.1 | Cuentan que el documento ya no existe, o son registro de su fecha |
| Seis tickets de la web con dos fechas | `docs/web-app/auditoria-post-lotes-2026-12-17/` | Proponen crear esos tickets; no son citas |
| `docs/TICKETS-INDEX.md`, `gateway/group_capability_manifest.json` | varios | Se generan y no van a git |
| Nombres de ejemplo (`x.md`, `feedback_a.md`…) y listas de candidatos | bancos y scripts de documentación | No son referencias |
| `marketing/` | — | Es de Lola |
