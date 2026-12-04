---
name: bandeja-de-hallazgos-vive-en-la-mini
description: hallazgos.py leer en la Max sale vacío; la bandeja real está en la Mini (~/Claude/flota/hallazgos/frank.jsonl)
metadata:
  type: reference
  indice: entorno
  titulo: "Bandeja de hallazgos en la Mini"
---

`python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos` en la Max dice «la bandeja no tiene hallazgos» porque
la Max no tiene `~/Claude/flota/hallazgos/frank.jsonl` (solo el `.lock`). Los ids del encargo están en la Mini:
`ssh mini "grep -h '<id>' ~/Claude/flota/hallazgos/frank.jsonl"`. Y un encargo que agrupa hallazgos puede asignar mal un
id (el 3-dic, `h-a6a1e08c98` venía como «≈» y era la marca «Escrito con tus datos de las…»): lee el texto del id.

Relacionado: [[feedback-encargo-de-hallazgos-puede-contradecir-una-decision]]
