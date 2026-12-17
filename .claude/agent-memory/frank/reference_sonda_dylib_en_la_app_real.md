---
name: sonda-dylib-en-la-app-real
description: Para ver qué pisa a qué dentro de UIKit sin recompilar Yala, se inyecta una dylib con swizzles en el simulador; el arnés mínimo solo no basta
metadata:
  type: reference
  titulo: Sonda dylib en la app real
  indice: simulador-y-capturas
---

En YAL-483 (16-dic-2026) el arnés mínimo de SwiftUI reprodujo una de las dos causas y dio 10 de 10 con el arreglo; la app real, en
dólares, seguía en 7 de 10. La segunda causa salió inyectando una dylib en la app ya compilada:
`SIMCTL_CHILD_DYLD_INSERT_LIBRARIES=<sonda.dylib> xcrun simctl launch …`, con swizzles de los setters de `UITextField` y
`backtrace()` cuando el cambio entra dentro de un repintado. Guion y fuente: `~/Claude/entregas/Yala--bugs-teclas-del-monto-y-ipad/medir-monto/`
(en la Max).

**Why:** compilar Yala para añadir un log cuesta minutos por vuelta; la sonda se recompila en un segundo.
**How to apply:** un arnés verde no cierra un fallo de tiempos: se mide también en la app, en el caso que peor salía. Dos avisos:
`axe key-sequence` deja el simulador en modo teclado físico y los XCUITest que tocan el teclado caen después (borrar el
simulador); y una espera rara de XCUITest se comprueba en la base antes de saltar la prueba (aquí era una fuga intermitente).
