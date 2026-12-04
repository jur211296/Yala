---
name: cfprefsd-del-simulador-con-lsof
description: Rojos de UserDefaults que solo salen en la 2.ª corrida seguida — mira los descriptores del cfprefsd del simulador con lsof desde el Mac; reiniciar lo cura.
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "cfprefsd del simulador con lsof"
---

Cuando casos que afirman un `removeObject` de `UserDefaults` caen solo en la segunda corrida seguida (y solos pasan),
busca en el log `Couldn't write values … Path not accessible` y en el del simulador `Too many open files` de `cfprefsd`.
Se mide desde el Mac: `ps -axo pid,command | grep "[c]fprefsd" | grep RuntimeRoot` da el del simulador y
`lsof -p <pid> | grep -c "Library/Preferences$"` cuenta las carpetas abiertas (tope ~256). Reiniciar el simulador lo
cura; una corrida corta con 400 dominios basta para reproducirlo en un minuto.

29-nov-2026: así se cazó que el barrido del conserje (`removePersistentDomain` de ~3.400 dominios al salir) dejaba
`cfprefsd` en 265. El arreglo y las cifras viven en la cabecera de `TestSimulatorJanitor.swift`. Lo que tardé: dos
corridas enteras persiguiendo «claves que se quedan» con fotos del `.plist` en disco, que mienten (el disco va por
detrás de `cfprefsd`). Relacionado: [[dos-corridas-un-simulador]], [[ui-tras-yalatests-entero-reinicia-el-simulador]].
