---
id: 2026-12-30-preferencia-nueva-no-llega-a-quien-actualiza-despues
status: backlog
priority: medium
area: "modo-nube, sync, preferencias"
created: 2026-12-30
updated: 2026-12-30
source: "Encontrado al hacer YAL-858; leído en el código, sin ejecutar en un iPhone"
toca:
  - Yala/Services/CloudSync/PrefsOutbox.swift
  - Yala/Services/CloudSync/CloudSyncRuntime.swift
---
# Lo que eliges en la web antes de actualizar el iPhone no le llega

**Qué le pasa a quien usa Yala.** Con el iPhone en la 2.3, dices en Yala web que te pagan el 25. Días después actualizas a la 2.4: el
iPhone no sabe el día y te lo vuelve a preguntar. Pasa con cualquier preferencia que estrene una versión.

## Por qué

El iPhone baja las preferencias desde la última que vio. La versión vieja recibe la nueva, no la conoce, la descarta y avanza
(`PreferenceSyncService.applyPulledPrefs`, `PrefsOutbox.recordPull`). Al actualizar, ya no la vuelve a pedir.

**El mismo hueco, al subir.** Un iPhone con una 2.4 de prueba anterior a YAL-858 que ya tenía el día 15 lo sube al actualizar aunque en
la web hayas puesto el 25, porque no ve lo de la web (`CicloDeCobroStore.uploadLocalValuesOnce`). Solo en teléfonos de prueba.

**También los interruptores del Resumen (YAL-875).** Con dos iPhone en la misma cuenta y uno sin actualizar: el nuevo apaga «Presupuestos
en riesgo», el viejo avanza sin entenderlo y, al actualizar, lo sigue enseñando. Si ahí se había apagado y vuelto a encender, además sube
ese «encendido» y lo devuelve al otro iPhone y a la web (`InsightsVisibilityUpload.uploadOnce`; el orden de las etiquetas, igual). Este
caso sí le puede pasar a cualquiera con dos teléfonos en la nube al salir la 2.4.

## Arreglo posible

Guardar junto al cursor qué claves conocía la versión que lo escribió y, si cambian, bajar una vez desde cero. Cuidado con
`prefs-pull-overwrites-a-pending-local-change-on-screen`: una bajada entera pinta encima de lo que aún no subió.
