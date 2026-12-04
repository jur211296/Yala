---
name: reference-locale-del-iphone-14-y-el-simulador
description: El iPhone 14 de QA va en es_ES@rg=pezzzz (español de España, región Perú); el simulador no lo reproduce por argumentos, y el locale se lee del evento de Sentry.
metadata:
  type: reference
  indice: entorno
  titulo: "Locale del iPhone 14 y el simulador"
---

El iPhone 14 de pruebas de Jürgen tiene idioma español (España) y región Perú: `Locale.current` = `es_ES@rg=pezzzz`
(medido el 2026-12-01 en `contexts.device.locale` de un evento de Sentry de la build 2.3 (13)). Con ese locale el
formateador del idioma no agrupa 4 cifras («1049.50») y sí 5+ («10,495.00»), con punto decimal de Perú.

**Dónde mirarlo:** el evento de Sentry (API con el token del Llavero `sentry-yala`, `GET
/api/0/organizations/yala-is/issues/<id>/events/latest/`); `devicectl` y Device MCP no lo dan. Los rastros del mismo
evento (`entries[type=breadcrumbs]`) dieron además la secuencia exacta de un cierre (`account/delete` → cambio de
almacén → crash a los 10 s).

**El simulador no lo reproduce** con `-AppleLanguages (es-ES) -AppleLocale es_ES@rg=pezzzz` en el lanzamiento: la app
siguió agrupando 4 cifras. Un test unitario con `Locale(identifier: "es_ES@rg=pezzzz")` sí discrimina (en el host de
tests da «1049.50»). Para la captura del «antes», la del barrido en el iPhone.

Relacionado: [[feedback-sentry-vacio-no-descarta-un-crash]], [[reference-conducir-el-iphone-real-con-device-mcp]].
