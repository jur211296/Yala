---
name: comercios-siembra-tardia-no-reproducida
description: «Comercios en común» con Aportar apagado — la siembra tardía de handleBecameActive no se reprodujo en la Max (29-nov-2026); el arreglo no depende de esa causa.
metadata:
  type: project
  indice: estado-del-trabajo
  titulo: "Comercios: siembra tardía no reproducida"
---

La siembra de prueba de «Comercios en común» llegó tarde en un gate de la Mini (29-nov-2026) y dejó «Aportar» apagado
en disco. En la Max, simulador propio y en reposo, `handleBecameActive` llegó 0,5–1 s después de `bootstrap()` y antes
de `uitest_ready` en los tres lanzamientos: no se reprodujo, y la causa de la Mini queda sin aislar.

**Why:** el arreglo siembra también en `bootstrap()` y borra el fichero con `-uitest-reset`; con la siembra de
`handleBecameActive` quitada a propósito la clase siguió 3/3, así que no hace falta conocer la causa para estar cubierto.

**How to apply:** si vuelve a salir rojo en la Mini, mira primero si fue la segunda corrida seguida (familia de
[[cfprefsd-del-simulador-con-lsof]]: un `removeObject` que no llega); si no, trazas `NSLog` en `handleScenePhase` y
`handleBecameActive` y `log show` del simulador por pid, como se hizo aquí.
