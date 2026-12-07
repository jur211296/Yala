---
id: interface-selector-picks-different-classes-per-run
status: done
priority: medium
area: "pruebas, gate, CI"
created: 2026-12-06
updated: 2026-12-07
card: tablero-el-selector-de-interfaz-de-lo-tocado-eli-2gqv
source: "encargo 2026-12-07-pruebas-inestables-ci-2-3-1 (lote de cierre de 2.3.1)"
---

# El selector de interfaz de lo tocado elegía clases distintas en cada corrida

**Qué pasaba:** `qa/scripts/interfaz-de-lo-tocado.py` decide qué clases de XCUITest corre el paso 3 de `/gate`.
Recorría conjuntos en el orden de hash de Python, que cambia en cada arranque. Sobre el mismo diff, dos corridas
seguidas dejaban dentro o fuera clases distintas (en el merge e723f84 de 2.3.1, `FavoritesCrudUITests` contra
`WelcomeFirstGroupCloseUITests`) y reordenaban motivos y puntos. El gate no era reproducible.

**Arreglo (PR #PRNUM):** cada recorrido que decide un empate va ordenado (`sorted`). Entre dos prefijos de
identificador que casan, gana el más largo y, a igual largo, el primero en orden alfabético. El banco
(`qa/scripts/interfaz-de-lo-tocado-test.sh`) suma el caso 31: corre el merge real #920 con `PYTHONHASHSEED=1` y `=2`
y exige el mismo plan, byte a byte. Va sin `python3 -I`, que ignora `PYTHONHASHSEED`.

**Medido en la Mini el 2026-12-07:**

| Merge | Antes | Después |
|---|---|---|
| #920 (techos 30 y 40) | 8 semillas, 8 planes distintos | 8 semillas, un solo plan |
| e723f84 (el de la card) | 4 semillas, 4 planes distintos | 4 semillas, un solo plan |
| bc9c9565fd y 823070344c | estables (solo tocan pruebas) | estables |

Banco: 31/31 con el arreglo, en ~6 s sin carga (~11 s con la Mac compilando a la vez). Con el script viejo cae solo el
caso 31.

**Cifra corregida en `.claude/rules/ci-qa.md`:** decía que el banco tarda ~100 s. Tardaba 246 s antes del arreglo del
3-dic y ~6 s después.
