---
name: fichero-vetado-si-el-resultado-lo-pide
description: Si cumplir un punto exige tocar un fichero vetado o fuera de toca:, se pregunta con opciones; Jürgen autoriza líneas mínimas
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Fichero vetado si el resultado lo pide"
---

Cuando el resultado pedido («el mismo que en Ver todo») vive en un fichero que el encargo veta o deja fuera de `toca:`,
se pregunta con 2-3 opciones (A: la línea mínima; B: un rodeo que da otro resultado; C: dejar el punto fuera) y se sigue
con lo demás. El 29-nov-2026 Jürgen eligió A para `ImageSelectionView` y `VoiceRecordingView`: «solo esas líneas mínimas,
nada más (otra sesión los reutiliza sin editarlos)», y anotarlo en «Decidido sin consultar».

**Why:** el veto era para no chocar con otra sesión, no para impedir el cableado; el rodeo habría dado un resultado distinto.
**How to apply:** comprobar con `turno_merge.py ver` que nadie toca el fichero, decirlo en la pregunta, y tocar solo la llamada.
Relacionado: [[la-condicion-del-encargo-puede-no-ser-suya]].
