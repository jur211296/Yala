---
name: revisor-checklist-se-queda-parado
description: El 2026-12-31 el agente revisor-checklist del gate estuvo 47 min parado sin avisar; mirar la hora de su fichero de salida a los 10 min y relanzarlo
metadata:
  type: project
  indice: medir-y-entregar
  titulo: "El revisor del gate puede quedarse parado"
---

En YAL-915 (31-dic-2026) el primer `revisor-checklist` dejó de escribir a los 2 min y siguió como «en marcha» 47 min. Los mensajes
quedaron en cola sin respuesta. El segundo, con el mismo encargo más «lee acotado y termina en 10 minutos», acabó en 2 min.

**Why:** nada avisa de un agente parado; esperé con las pruebas y casi cierro sin su informe, que traía 5 fallos reales.
**How to apply:** a los 10 min sin noticia, `stat -L -f "%Sm"` sobre su `.output` (sin leerlo). Si no se mueve, detenerlo y lanzar
otro. Merece la pena esperar su informe antes del commit.
