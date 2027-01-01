---
id: 2027-01-01-borrar-datos-publica-un-tema-que-nadie-eligio
status: backlog
priority: low
area: "settings, cloud-prefs"
created: 2027-01-01
updated: 2027-01-01
source: Revisor con checklist, en el arreglo de conflictos del PR 1832.
toca:
  - Yala/App/Theme/ThemeManager.swift
---
# Borrar los datos deja guardado en la cuenta un tema que nadie eligió

**Qué le pasa a la persona.** Tras borrar sus datos, la cuenta puede quedar con «Liquid Glass» como tema elegido, y Yala web abre con él en vez
de seguir como estaba. En el iPhone no cambia nada y no se hereda nada de otra persona.

**Dónde.** Leído en el código, sin reproducir. `ThemeManager.resetToDefaults()` corre después del borrado (`ContentView`, `UserDataResetView`)
y asigna `userChoice` y `translucentVariant`; sus `didSet` llaman a `TemaEnLaCuenta.publicar` (YAL-883), que vuelve a escribir la clave recién
borrada, la sube si hay destino y pone la marca de subido.

**Prueba de cierre.** Tras `resetToDefaults()` no hay valor en `temaDeLaApp` ni marca de subido, y elegir un tema a mano se sigue publicando.
