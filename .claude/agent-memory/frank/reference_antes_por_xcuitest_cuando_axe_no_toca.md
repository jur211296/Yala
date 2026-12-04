---
name: antes-por-xcuitest-cuando-axe-no-toca
description: Con la app base del scheme Yala en el SE, axe no abría Nuevo registro; el «antes» se sacó con el XCUITest del lote antes de editar ese fichero
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "El «antes» por XCUITest si axe no toca"
---
30-nov-2026, iPhone SE iOS 27.2: `axe tap` sobre `panel_action_new` decía «completed» y la hoja no se abría (también tras reiniciar el simulador); XcodeBuildMCP `snapshot_ui` daba timeout. Lo que funcionó: escribir el XCUITest con `YALA_CAPTURE_DIR`/`YALA_CAPTURE_PREFIX` (vía `TEST_RUNNER_…`), editar primero los ficheros que no se capturan y correr el caso ANTES de tocar el fichero visual; el mismo caso da después el «después» y, si afirma algo, cae con el código viejo.
