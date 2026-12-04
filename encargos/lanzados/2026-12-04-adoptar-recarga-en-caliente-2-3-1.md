Yala
# Adoptar la recarga en caliente de Swift en 2.3.1: ayudante solo en DEBUG, comprobación de binarios y texto en CLAUDE.md
---
toca: Yala/App/Debug/HotReloadRemount.swift, Yala/App/YalaApp.swift, scripts/hot-reload/, docs/hot-reload-swift.md, qa/scripts/hot-reload-test.sh, CLAUDE.md, tickets/backlog/2026-12-03-adoptar-recarga-en-caliente.md, tickets/done/2026-12-03-adoptar-recarga-en-caliente.md
esfuerzo: medium
cierre: cierra-sola
---

## Contexto
Jürgen decidió el 3-dic adoptar la recarga en caliente de Swift en **2.3.1** (no en 2.4) porque ahorra de 70 a 90 s por cambio de interfaz en las sesiones. La prueba (PR 1301, ya mergeado en 2.4) dejó el veredicto «adoptar con límites»: un cambio de interfaz se ve en ≈1,7 s; el motor (InjectionLite 3.0.3) no deja rastros en Debug-Dev, Release-Dev ni Release. Informe completo: `docs/hot-reload-swift.md` en `origin/2.4` (sección «Encargo de adopción propuesto»).

## Qué se pide
0. Partiendo de `origin/2.3.1`, trae SOLO `scripts/hot-reload/` y `docs/hot-reload-swift.md` desde `origin/2.4` (`git checkout origin/2.4 -- scripts/hot-reload docs/hot-reload-swift.md`). No mergees 2.4 en 2.3.1 ni traigas capturas, tickets ni nada más de 2.4.
1. Añade `Yala/App/Debug/HotReloadRemount.swift`, todo dentro de `#if DEBUG`: un `ViewModifier` que remonta la raíz con `.id(tick)` al recibir `INJECTION_BUNDLE_NOTIFICATION`, y aplícalo en `YalaApp.windowContent()` dentro de `#if DEBUG` (3 líneas en `YalaApp.swift`). Comprueba con `nm`/`otool`/cadenas que **Release y Release-Dev no lo contienen** y pega la evidencia en el cierre. Si no puedes garantizarlo, no mergees y explícalo.
2. Pasa el acumulado de logs y las tres señales de `hr.sh wait` (salidas 1, 3 y 4) a una prueba de shell en `qa/scripts/hot-reload-test.sh`. Si el CI de scripts exige registrarla en alguna lista, hazlo sin tocar otros bancos más de lo necesario.
3. Añade el texto «Recarga en caliente» al `CLAUDE.md` (propuesto en el informe), incluido que cada recarga remonta la pantalla y que no sustituye al `/gate`.
4. Verifica en el simulador (o el iPhone 14 por Device MCP) un cambio real de interfaz recargado y súbelo como `capturas/hot-reload-adopcion/antes.png` y `despues.png`.

## Cómo trabajar
- Versión **2.3.1**: base `origin/2.3.1`, PR contra `2.3.1`. NADA entra en `2.3` ni en `1.0`. El único cambio en código de la app es el archivo `#if DEBUG` y su uso en `YalaApp.swift`; no toques nada más de `Yala/`.
- Antes de editar `YalaApp.swift` mira con `mirar` que ninguna sesión viva lo toque. Todo ticket lleva card (enlázala o créala con `tablero`).
- Pasa por el gate normal y por el revisor con checklist: aunque es solo DEBUG, es código dentro del arranque de la app.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala. Un solo DerivedData sin caché de compilación, borrado al cerrar. Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; apágalos al terminar. Ninguna espera de más de 3 min sin escribir avance.
- Toma el turno de merge con `turno_merge.py` antes de mergear/empujar al final.

## Cierre
Cierra sola con /cerrar-total cuando el PR esté mergeado en `2.3.1` (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»), la evidencia de binarios y el informe como Página. La medición de una semana del informe queda como nota en el cierre, no como trabajo de esta sesión.

## Paso 0 — decisiones (resueltas en autónomo, bypass, nocturno)

1. **Base.** El worktree nació en `2.3`; se movió con `git reset --keep origin/2.3.1` antes de tocar nada. PR contra `2.3.1`.
2. **Dónde va el modificador.** En la rama `if let container` de `windowContent()`, como sufijo `#if DEBUG .hotReloadRemount() #endif` sobre `rootView(container:)`, por fuera de su `.id(generation)`: 3 líneas, sin reestructurar el `@ViewBuilder`. La rama `SignOutRelaunchView` no se remonta (no hay nada que verificar ahí).
3. **Notificación.** Nombre literal `INJECTION_BUNDLE_NOTIFICATION` (el mismo que observa el shim), entregada en el hilo principal; sin motor inyectado no llega nunca, así que en Debug normal no cambia nada.
4. **Proyecto.** `Yala/` es grupo sincronizado: el archivo nuevo entra solo en el target `Yala`, sin tocar `project.pbxproj`. Release y Release-Dev no definen `DEBUG` (medido en el pbxproj), y se comprueba en binario con `nm`/`strings`.
5. **Prueba de shell.** `qa/scripts/hot-reload-test.sh` ejercita `archive_log` y `cmd_wait` con logs y eventos sintéticos (sin simulador). Se registra como paso en `qa.yml`, igual que los otros bancos, solo una línea.
6. **Ticket.** No existe en `tickets/backlog/`: se crea directamente en `tickets/done/` con su card en el tablero.
7. **Captura.** Antes/después en el simulador (segundo simulador si el principal está ocupado) con un cambio de valor real (espaciado) recargado y luego revertido; el cambio no se commitea.
