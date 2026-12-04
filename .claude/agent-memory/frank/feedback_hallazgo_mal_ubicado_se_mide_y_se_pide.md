---
name: hallazgo-mal-ubicado-se-mide-y-se-pide
description: Un encargo que atribuye un hallazgo a un fichero puede equivocarse; se mide en el simulador, se localiza el real y se pide ampliar el toca con A/B
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: "Hallazgo mal ubicado: mide y pide"
---
Cuando el encargo dice «X está en el fichero F» y al medir X vive en otro fichero fuera del `toca:`, se mide antes de tocar nada, se comprueba que ningún PR ni sesión lo toque y se pide con `preguntar-bot` en opciones A (arreglarlo aquí, recomendada) / B (hallazgo con ticket). Jürgen contestó A las dos veces en minutos (30-nov: «Tenden-cias» no era la guía sino los accesos de Resumen; el «Mensual» de poco contraste era el asistente, no Planning/Components).

**Why:** dos de seis puntos del pulido 2.3 traían la ubicación equivocada; arreglar el fichero nombrado no habría cerrado nada.
**How to apply:** en lotes de hallazgos «encontrados» por otras sesiones, reproduce cada uno antes de editar; si el real está fuera del toca, pregunta y sigue con el resto mientras llega la respuesta. Ver [[la-condicion-del-encargo-puede-no-ser-suya]].
