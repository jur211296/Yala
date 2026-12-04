---
name: tras-un-mutante-recompila-antes-de-capturar
description: Restaurar el código tras correr un mutante NO restaura el .app de DerivedData; una captura sin recompilar enseña el mutante.
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Tras un mutante, recompila antes de capturar"
---

Tras correr un mutante (`xcodebuild test` con el código mutado) y restaurar el fuente, el `Yala.app` de DerivedData
sigue siendo el MUTANTE hasta el siguiente build. El 29-nov-2026 instalé ese `.app` para el «después» y el total hormiga
salía sin «≈»: parecía que el arreglo no funcionaba. La fecha del `Yala.debug.dylib` (16:14, la hora del mutante) lo
delató.

**Why:** costó una vuelta de diagnóstico y casi un «no funciona» falso en el cierre.

**How to apply:** después de un mutante, `xcodebuild build` antes de instalar para capturas o QA a mano; o saca las
capturas antes de mutar. Ante un «después» que no cambia, mira la hora del dylib contra la del último build limpio.
Relacionado: [[el-comando-mutante-restaura-con-trap]].
