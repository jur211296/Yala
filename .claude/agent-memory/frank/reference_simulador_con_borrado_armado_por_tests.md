---
name: simulador-con-borrado-armado-por-tests
description: la suite unitaria deja cloudSync.signOutWipeArmed=true en las preferencias de Yala Dev del simulador y calla a los escritores (widget, resumen de la Bandeja) en el QA a mano
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Borrado armado que deja la suite"
---

Medido el 2026-11-29: tras correr `YalaTests` entero, la consola de Yala Dev en el simulador decía «WidgetDataCache:
updateCache SUSPENDIDO — wipe armado» y ningún escritor que mire `isSignOutWipeArmed()` corría. La clave
`cloudSync.signOutWipeArmed` (y `cloudSync.signOutWipeIncludesGroups`) quedaba en `true` en
`<contenedor de datos>/Library/Preferences/com.jurgenschmidt.yala.dev.plist`; `-uitest-reset` no la quita.

**How to apply:** si en QA manual algo que escribe tras guardar «no hace nada», mira la consola por «wipe armado». Se quita
con la app cerrada: `plistlib` en ese plist (plutil no sirve: las claves llevan puntos y las lee como ruta) y
`launchctl kickstart -k system/com.apple.cfprefsd.xpc.daemon` dentro del simulador. Ver [[probar-una-extension-de-avisos-en-el-simulador]].
