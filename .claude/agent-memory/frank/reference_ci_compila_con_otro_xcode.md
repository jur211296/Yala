---
name: reference-ci-compila-con-otro-xcode
description: El CI compila con Xcode 27.1 y la Mini solo tiene 27.2 (29-nov-2026); un error de compilación del CI puede no reproducirse en local.
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "El CI compila con otro Xcode"
---

El runner del CI usa `/Applications/Xcode_27.1.app`; la Mini, solo `/Applications/Xcode.app` (27.2). Medido el
2026-11-29 con el PR de robustez de avisos: `ForEach(categories)` pedía `Category: Identifiable` en el CI y compilaba
verde en local, en limpio y forzando el fichero.

**How to apply:** ante un rojo de compilación del CI que no sale en local, mira la versión de Xcode en el log
(`grep Xcode_ run.log`) antes de buscar la causa en el código. Si no se puede reproducir, la salida barata es quitar
la inferencia que falla (p. ej. `id:` explícito), no perseguirla. Vuelve a medir: la versión del runner cambia.
