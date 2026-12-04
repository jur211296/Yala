---
name: qa-guiado-lo-que-ya-probo-lo-da-por-bueno
description: En el QA guiado Jürgen convierte la tanda en recorrido libre — reporta bugs al vuelo, da por buenas pruebas ya hechas y elige versión por bug
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "QA guiado: lo que ya probó lo da por bueno"
---

En el QA guiado de la build 13 (30-nov-2026) Jürgen no siguió el guion al pie: recorrió la app como usuario nuevo y
reportó bugs al vuelo («anótalo para 2.4 como bug alto»). Las pruebas que ya había hecho en su cuenta, o que no quiso
repetir (Pro con Sandbox, Volver a tu iCloud), las dio por buenas con un «dala por done».

**Why:** su tiempo en el teléfono es lo caro; repetir lo que ya vio le parece trámite. Las ideas de producto («que diga
Volver en vez de Suscribirse») salen mientras prueba y quiere que queden en card, no discutidas en el momento.

**How to apply:**
- Un hallazgo suyo va a card en el acto (mide en el código si es bug o diseño antes de crearla) y se vuelve al paso.
- Si dice versión y prioridad, esas mandan; si no, 2.3 cuando rompe lo que las notas de la build venden, si no 2.4.
- «Ya lo probé» o «dala por done» cierra la card con esa evidencia («dada por buena por Jürgen, sin repetir»).
- Revisar las cards fuera del guion una a una (PR mergeado + prueba) fue lo que eligió frente a dejarlas o cerrarlas
  todas a ciegas. Relacionada: [[barrido-cubre-toda-la-version]], [[qa-en-vivo-con-jurgen-mira-y-sigue]].
