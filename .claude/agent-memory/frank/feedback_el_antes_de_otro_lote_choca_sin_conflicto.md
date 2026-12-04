---
name: el-antes-de-otro-lote-choca-sin-conflicto
description: Al rebasar un lote sobre otro mergeado después, las pruebas del otro pueden fijar el «antes» que tu lote arregla: git no marca conflicto y salen rojas (3-dic-2026)
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: "El «antes» de otro lote choca sin conflicto"
---

Al rebasar el PR del lote L09 (emparejar por importe) sobre 2.3.1, que ya tenía la capa de IA liviana, git solo marcó
tres conflictos de texto. Lo que de verdad chocaba eran tres pruebas de la capa (lógica, servicio y XCUITest) y una
columna del banco de la IA (`gateway/bench/cases/inbox.enrich.json`): fijaban «solo reglas = una pregunta, Apple One
con el cobro equivocado», justo el «antes» que L09 arreglaba.

**Why:** dos lotes sobre el mismo caso escriben su «antes» y su «después»; el que entra primero congela el «antes» del
otro como contrato. Sin correr las suites del otro lote, el rebase parece limpio.

**How to apply:** al rebasar sobre un lote hermano, corre también SUS suites (unit e interfaz), no solo las tuyas; si
caen por el «antes», se actualizan al comportamiento nuevo con una línea de por qué, en su propio commit. Ver
[[merge-corto-que-falta-lo-hace-la-sesion]].
