---
name: gate-con-base-2-3-1
description: En un lote de 2.3.1 el selector del revisor y el de interfaz comparan contra origin/2.3 por defecto y meten PR ajenos; pasar --base origin/2.3.1
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Gate con base 2.3.1"
---

En una rama que nace de `origin/2.3.1` (o `2.4`), `checklist-elegir.py` e `interfaz-de-lo-tocado.py` calculan el diff
contra `origin/2.3` si no se les dice otra cosa, y como 2.3.1 lleva muchos merges por delante el revisor recibía 10
ítems de PR ajenos (nube, formularios) en vez de los 2 propios (medido el 3-dic-2026, lote B de hallazgos).

**Why:** el gate sigue escrito para 2.3; las ramas de integración nuevas (2.3.1, 2.4) llegaron el 2-dic.
**How to apply:** `checklist-elegir.py --base origin/2.3.1 --reglas origin/2.3` y `interfaz-de-lo-tocado.py --base
origin/2.3.1`. Las reglas se siguen leyendo de 2.3. Lo mismo para `2.4`.
