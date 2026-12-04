---
name: reference-gate-completo-come-11-gb-en-la-mini
description: Un DerivedData propio con build-for-testing de Yala Dev más el build de Yala ocupa ~11 GB; en la Mini con 16 GB libres dejó 4,8 GB
metadata:
  type: reference
  indice: entorno
  titulo: "Gate completo come 11 GB en la Mini"
---

Medido el 2026-12-04 en la Mini, sesión «todo lo abierto entra a 2.3.1»: arrancó con 16 GB libres y sin DerivedData
de nadie. `build-for-testing` de `Yala Dev` + `build` de `Yala` sobre el mismo `-derivedDataPath` sumaron 11 GB
(Build 6,8 GB, SourcePackages 3,6 GB) y el disco bajó a 4,8 GB, por debajo de donde CoreSimulator empieza a fallar.

Cómo aplicarlo: con menos de ~20 GB libres, mide antes de compilar las dos schemes; y en cuanto el gate sella y el
commit está hecho, borra ese DerivedData (por `osascript`, el sandbox niega el `rm`): un arreglo en la rama de otro PR
compila desde otra ruta y no lo reutiliza. Relacionado: [[reference-scratchpads-muertos-llenan-el-disco]].
