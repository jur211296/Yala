---
name: feedback-device-mcp-sin-device-va-al-iphone-14
description: Una llamada de Device MCP sin `device` va al aparato que Device MCP refleja (casi siempre el iPhone 14), aunque `select_device` del simulador acabe de fallar; en el simulador se conduce con simctl/axe y su UDID
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Device MCP sin device va al iPhone 14"
---

Para el simulador, **no uses Device MCP**: conduce con `xcrun simctl` y `axe`, siempre con el UDID. Y en cualquier
llamada de Device MCP, pon `device` explícito.

**Why:** el 7-dic-2026 (lote «cierre de sesión y pruebas» de 2.3.1), para sacar capturas en el simulador, `select_device`
del iPhone 17 Pro falló porque Device MCP Free solo refleja un aparato y estaba reflejando el iPhone 14. El `launch_app`
siguiente, sin `device`, fue al **iPhone 14**: lanzó Yala Dev con `-uitest -uitest-reset -uitest-seed minimal`. Los
registros no se tocaron (el modo prueba usa archivos aparte, `YalaModel-UITest`) y no había sesión de Yala, pero el reset
de prueba limpió preferencias de Yala Dev en ese teléfono. El encargo prohibía tocar datos del iPhone 14. Se le contó a
Jürgen en el cierre.

**How to apply:** si un `select_device` falla, para: ninguna llamada siguiente sin `device`. Antes de tocar el iPhone 14,
`candado_dispositivo.py estado`; y para el simulador, `simctl launch <udid> …` + `axe … --udid <udid>` (toca por
coordenadas solo con el elemento dentro de la pantalla: `axe tap --id` sobre uno fuera toca otra fila). Relacionado:
[[feedback-iphone-14-libre-para-pruebas]], [[feedback-device-mcp-lo-enciende-jurgen]].
