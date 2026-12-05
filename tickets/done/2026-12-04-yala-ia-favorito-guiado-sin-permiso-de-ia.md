---
id: 2026-12-04-yala-ia-favorito-guiado-sin-permiso-de-ia
status: done
priority: medium
area: yala-ia, pruebas de interfaz
created: 2026-12-04
updated: 2026-12-05
source: card tablero-yala-ia-crear-un-favorito-pide-el-permis-orrp; lote nocturno A de 2.3.1
---

# Yala IA: crear un favorito paso a paso caía en 2.3.1 (no se reproduce)

## Qué se midió (5-dic, Mini, iPhone 17 Pro con iOS 27.2, `Yala Dev`)

`IAGuiadosUITests.test_favorite_stepByStep_savesIt` **pasa** en el árbol del lote (42,7 s) y en la suite final, solo en
el simulador con la cola.

- El sospechoso del encargo (#1297, f3e789fd5) no toca el chat ni los guiados.
- Entre v2.3 y 2.3.1 cambiaron en `Chat/`: 59217ad328, 70e92f1517, 33e1cff3c4 y el «+» único (L01).
- La regla de producto de la card se cumple: el guiado de favorito no manda nada a la IA y no pide el permiso.

## Hipótesis (inferida, sin medir)

El rojo era inestable: un toque justo después de `typeText` que cae donde estaba otro control mientras el teclado
entra (`.claude/rules/testing.md`, «Tocar algo justo después de `typeText`…»). Si cae sobre el micrófono del chat,
aparece el aviso de voz y parece que el guiado pide el permiso. Para arreglarlo habría que tocar
`Yala/App/Views/Chat/Guiados/` o la prueba, y en esa carpeta trabaja otra sesión (`pulido-2-3-1-hallazgos`).

## Si vuelve a caer

Mirar el vídeo del `.xcresult`: si el último toque cae en `chat_mic`, es esa carrera y va a la cuarentena
(`qa/cuarentena.json`) con dueño, o la prueba espera teclado quieto antes de tocar.
