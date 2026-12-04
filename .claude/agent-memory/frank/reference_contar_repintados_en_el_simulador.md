---
name: contar-repintados-en-el-simulador
description: Cómo medir «se repinta sin parar» en el simulador sin confundir el cursor con un bucle, y tres trampas del grabador, axe y NSLog (29-nov-2026)
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Contar repintados en el simulador"
---

Medido el 2026-11-29 en el SE (iOS 27.2) persiguiendo «Nuevo registro se repinta sin parar (81 fotogramas en 8 s)».

- **`simctl io recordVideo` cuenta el cursor**: con un campo enfocado y texto escrito salen ~80 fotogramas en 8 s
  (tandas de 5 a ~38 ms, ciclo de 1 s) solo por el parpadeo con fundido del cursor del sistema; con el campo vacío, 1.
  Antes de llamar «bucle» a un recuento de fotogramas, compara dos fotogramas con
  `magick a.png b.png -compose difference -composite -threshold 30% -trim info:` y mira dónde cae el cambio.
  El testigo de verdad es `let _ = Self._printChanges()` en el `body` (sale por `--console-pty`).
- **Parar el grabador con `kill -INT` del `xcrun` NO lo para**: el `simctl` hijo sigue y el siguiente sale «A recording
  is already in progress». Usa `pkill -INT -f "recordVideo --force <ruta>"`; un `timeout` lo deja colgado igual.
- **Con `--console-pty`, `NSLog` va a la consola y no al `log stream`** (con XCUITest sí va al log). Y no escribas tus
  marcas con `>>` en el mismo fichero de la consola: el lanzador escribe con su propio offset y las pisa.
- **`axe tap` dice «completed successfully» y no cambia la pestaña ni el chip de Estadísticas** (iOS 27.2): para
  conducir, `tap` de XcodeBuildMCP con el `elementRef` del último `snapshot_ui`.

Ver [[medir-en-simulador-salida-y-pid]], [[simulador-con-axe-si-device-mcp-espeja-el-iphone]].
