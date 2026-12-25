---
name: reference-medir-una-tanda-de-la-nocturna-en-github
description: Para medir un cambio de la nocturna de interfaz sin esperar a la noche, rama prueba/… con qa.yml recortado a ui-build + ui y una matriz con y sin el cambio; ~2 h 20 min
metadata:
  type: reference
  titulo: Medir una tanda de la nocturna en GitHub
  indice: medir-y-entregar
---

Un cambio de la nocturna de interfaz se mide de día con una rama `prueba/…`: `qa.yml` recortado a `ui-build` + `ui`, la
misma tanda dos veces en la matriz (con y sin el cambio) y `gh workflow run qa.yml --ref prueba/…`. El vigilante solo
cuenta corridas de la rama por defecto, así que no se come la nocturna, y sin el job `aviso` no despierta a nadie.

**Why:** el 25-dic-2026 (YAL-769) costó ~2 h 20 min (47 de build en frío, ~80 de tanda) y dio la comparación en la misma
hora y el mismo build; comparar solo con la noche anterior no vale, porque las tandas se cortan o no consiguen Mac.
**How to apply:** lánzala lo primero de la sesión y trabaja en lo demás mientras. Al terminar, borra la rama.
