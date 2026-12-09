---
id: 2026-12-03-adoptar-recarga-en-caliente
status: done
priority: medium
area: tooling
created: 2026-12-03
updated: 2026-12-04
card: tablero-adoptar-la-recarga-en-caliente-de-swift-3f9y
source: "decisión de Jürgen del 3-dic sobre la prueba de recarga en caliente (docs/hot-reload-swift.md)"
---
# Adoptar la recarga en caliente de Swift en 2.3.1

Jürgen decidió el 3-dic adoptarla en 2.3.1, con límites: ahorra de 70 a 90 s por verificación de interfaz.

- **Ayudante en la app, solo DEBUG:** `Yala/App/Debug/HotReloadRemount.swift` remonta la raíz al recibir
  `INJECTION_BUNDLE_NOTIFICATION`; se aplica en `YalaApp.windowContent()` dentro de `#if DEBUG`. Sin el motor
  inyectado la notificación no llega y no cambia nada.
- **Binarios:** Release y Release-Dev compilados sin rastro del ayudante (evidencia de `nm`/`strings` en el PR).
- **Herramienta:** `scripts/hot-reload/` y `docs/hot-reload-swift.md`, traídos de 2.4.
- **Banco:** `qa/scripts/hot-reload-test.sh` (acumulado de logs y señales 1, 3 y 4 de `hr.sh wait`), en el
  job `coverage-index`.
- **Regla de uso:** sección «Recarga en caliente» del `CLAUDE.md`.

Queda fuera, como nota: medir una semana cuántas verificaciones visuales usaron la recarga y cuántas
acabaron reconstruyendo.
