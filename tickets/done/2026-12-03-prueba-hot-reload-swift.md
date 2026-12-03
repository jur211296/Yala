---
id: 2026-12-03-prueba-hot-reload-swift
status: done
priority: medium
area: tooling
created: 2026-12-03
updated: 2026-12-03
source: card «Probar la recarga en caliente de Swift para verificar interfaz más rápido» (tablero, 2.4)
---
# Probar la recarga en caliente de Swift (InjectionLite) en Yala

Prueba con veredicto, no adopción. Pedida por Jürgen el 3-dic a partir del artículo de Aswin
(«I cut my iOS edit loop from minutes to about a second»).

**Veredicto: adoptar con límites**, condicionado a aceptar un ayudante de 15 líneas en `#if DEBUG`
dentro de la app: SwiftUI no repinta lo ya montado y desde el dylib no hay forma de forzarlo.

- Recarga: ≈1,7 s los guardados siguientes y ≈2,6 s el primero, frente a 72-91 s del ciclo normal.
- Fiel: la pantalla tras 5 ajustes recargados coincide con la reconstruida salvo el reloj (0,06 %).
- Compilación en frío con banderas: +2 % (218 s frente a 214 s), dentro del ruido.
- Tumba la app: añadir o quitar modificadores y propiedades guardadas. Sin efecto: archivos de
  widgets o Share. `hr.sh wait` lo detecta (salidas 1-4).

Informe, matriz y tiempos: `docs/hot-reload-swift.md`. Herramienta: `scripts/hot-reload/`.
Capturas: `capturas/2026-12-03-hot-reload/`. Lo siguiente es decisión de Jürgen: adoptar (encargo
propuesto en el informe) o descartar.
