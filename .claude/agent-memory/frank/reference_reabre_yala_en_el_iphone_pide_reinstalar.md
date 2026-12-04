---
name: reabre-yala-en-el-iphone-pide-reinstalar
description: En el iPhone 14, el paso «Un último paso: reabre Yala» de la puerta de Grupos solo sale tras reinstalar Yala Dev (devicectl uninstall + install); tras cerrar sesión no sale
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "«Reabre Yala» en el iPhone pide reinstalar"
---

Medido el 2026-12-01 (barrido final antes de la build 16, iPhone 14, Yala Dev 2.3 + PR 1278):

- Tras **cerrar sesión**, «Dividir gastos con amigos › Entrar con Google › Solo crear mi cuenta» va directo a Google:
  no hay paso de reabrir, así que el arreglo del camino guardado (Google y «Solo crear mi cuenta» tras reabrir) no se ejerce.
- Para que salga, **instalación limpia**: `xcrun devicectl device uninstall app --device <udid> com.jurgenschmidt.yala.dev`
  y `install app` del `.app` de `Debug-Dev-iphoneos`. Ese camino gira ~45 s, avisa «se perderán 82 cambios»
  (card de 2.4, la instalación nueva por la puerta de Grupos) y con «Esperar» llega a «Vuelve a abrir Yala».
  Reabrir = `terminate_app` + `launch_app` de Device MCP.
- El iPhone 14 está en región es-ES: la entrada sale «Dividir un ticket», no «Dividir una boleta». Es la variante
  regional, no un bug.

Relacionado: [[conducir-el-iphone-real-con-device-mcp]].
