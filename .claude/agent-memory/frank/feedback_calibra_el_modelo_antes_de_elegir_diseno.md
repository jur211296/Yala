---
name: calibra-el-modelo-antes-de-elegir-diseno
description: Antes de elegir un diseño con una simulación, comprueba que reproduce lo medido y por separado en cada régimen; en el CI la primera versión daba por buena una opción que en días normales empeoraba
metadata:
  type: feedback
  titulo: Calibra el modelo antes de elegir el diseño
  indice: medir-y-entregar
---

Una simulación sirve para elegir diseño solo si reproduce lo que ya mediste, y en cada régimen por separado.

**Why:** 2026-12-24, YAL-738. La primera simulación de la cola del CI mezclaba días normales y días sin Mac y decía que
un solo Mac por PR ganaba siempre (72 frente a 90 min). Al calibrarla contra lo medido (71 min reales en días normales),
un solo Mac salía **peor** que lo de antes, y el diseño cambió a «un Mac más un ayudante opcional» cuando ya estaba todo escrito.
También se perdieron dos corridas de 45 min intentando 2 y 3 simuladores a la vez: el límite del runner es la memoria.

**How to apply:** antes de escribir el cambio, corre el modelo con el diseño de HOY y compáralo con la mediana medida de
ese mismo periodo. Si no cuadra, arregla el modelo primero. Y en la mediana de PR, mira aparte los que llevan código: los de
solo documentos acaban en 3 min y mueven la cifra más que el CI. Relacionado: [[medir-el-ci-con-la-api-de-actions]].
