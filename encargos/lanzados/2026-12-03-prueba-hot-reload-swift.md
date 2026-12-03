Yala
# Probar si la recarga en caliente de Swift (InjectionLite) acelera la verificación visual de Yala, y en qué casos funciona
---
toca: scripts/hot-reload/, docs/hot-reload-swift.md, capturas/2026-12-03-hot-reload/, tickets/done/2026-12-03-prueba-hot-reload-swift.md, tickets/backlog/2026-12-03-prueba-hot-reload-swift.md
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Jürgen compartió un artículo (https://x.com/aswincode/status/2128239979050696812, «I cut my iOS edit loop from minutes to about a second», de Aswin) sobre recarga en caliente de Swift para agentes. Esquema del artículo:
- Solo para simulador. Se compila con `OTHER_LDFLAGS="-Xlinker -interposable"` y `EMIT_FRONTEND_COMMAND_LINES=YES`, sin caché de compilación de Xcode, y con `-resultBundlePath` para que `xcodebuild` deje el log completo.
- El motor es InjectionLite (https://github.com/johnno1962/InjectionLite, MIT, un solo mantenedor: fijar versión). Se compila junto con un shim pequeño como UN dylib solo de simulador y se inyecta al lanzar con `SIMCTL_CHILD_DYLD_INSERT_LIBRARIES`, NUNCA enlazado al target de la app (así no puede llegar a TestFlight ni a release).
- Un ayudante solo de debug recorre ventanas y view controllers al recargar y llama `setNeedsLayout`/`setNeedsDisplay` (en SwiftUI, su equivalente de refresco), y muestra una píldora arriba con el tiempo o el error de compilación.
- El shim escribe una línea JSON por evento a un log que lee el host (no usar `simctl --stdout=/tmp`), y un script de espera bloquea hasta que haya una recarga posterior a la fecha de modificación del archivo: exit 0 recargó, exit 1 no compiló (con archivo:línea), timeout con pista.
- Calentamiento: tras lanzar, esperar la señal de que el motor vigila y tocar un archivo desechable, porque el motor pierde el primer guardado. Vigilar solo el worktree actual.
- Cifras del autor (NO verificadas, son lo que hay que comprobar): app grande, 55 s por cambio con reconstrucción; con recarga, ~7,9 s el primer guardado de un archivo y ~0,9 s los siguientes; compilación en frío ~10 % más lenta. No recarga cambios en la forma de un tipo (propiedad guardada, caso de enum, firma), genéricos, assets, catálogos de cadenas, xcconfig, Package.swift ni macros.

Yala es sobre todo SwiftUI + SwiftData + `@Observable`, con varios targets (app, widgets, share, notificaciones). El artículo habla de UIKit, así que NADA se da por hecho: hay que medir. Versión: **2.4** (base `origin/2.4`). NO entra en 2.3.1, ni en 2.3, ni en 1.0, y NO se mergea sin la decisión de Jürgen.
Card: «Probar la recarga en caliente de Swift para verificar interfaz más rápido» (enlázala y muévela con `tablero`).

## Qué se pide
Es una PRUEBA con veredicto, no una adopción. Todo en una rama aparte desde `origin/2.4` (PR en BORRADOR hacia `2.4`, sin auto-merge).
1. Montaje solo de simulador, sin tocar `Yala.xcodeproj` ni los ajustes de build normales: las banderas van por línea de comandos desde un script en `scripts/hot-reload/` (lanzar, esperar recarga, apagar). Compilar InjectionLite + shim en un dylib aparte con versión fijada y anotada. Verificar con `otool`/`nm` que el binario de la app en debug, beta y release NO contiene InjectionLite ni el shim.
2. Ayudante de refresco: si exige tocar código de la app, debe quedar dentro de `#if DEBUG` y en un archivo aparte; si se puede evitar inyectándolo en el dylib, mejor. Si no se puede sin tocar la app, dilo y no lo hagas en silencio.
3. Mide, en el simulador (en la Mini 1 simulador; en la Max hasta 2; también puedes usar el iPhone 14 por Device MCP solo para comparar visualmente, la recarga es de simulador): tiempo de compilación en frío con y sin las banderas, primer guardado de un archivo, guardados siguientes, y el ciclo normal (compilar + instalar + relanzar + volver a la pantalla) en 3 pantallas reales de Yala. Cada medición con 3 repeticiones y la mediana; registra memoria y CPU de la Mini mientras corre.
4. Matriz de casos, cada uno con resultado «recarga / no recarga / recarga pero queda en mal estado», si conserva el estado de la pantalla (sheet abierto, scroll, datos de SwiftData) y el tiempo: cambiar espaciado/color/fuente en una vista SwiftUI; cambiar un texto fijo; cambiar una cadena del catálogo de cadenas (esperable: no); cuerpo de método en un `@Observable`; lógica de un view model; agregar propiedad guardada; agregar caso de enum; cambiar una firma; una vista genérica; un cambio en un archivo compartido con el target de widgets; un cambio en un archivo de la Share extension; modo oscuro y tamaños de letra grandes tras recargar; dos sesiones en dos worktrees a la vez (que no se recarguen entre sí). Agrega los casos extra que descubras.
5. Prueba el flujo de agente completo: haz 5 ajustes visuales reales y chicos (descártalos después, no van a ningún PR de producto) verificando cada uno con el script de espera y una captura, y compara contra hacerlo con reconstrucción. Anota si algún «Reloaded» dejó la app en estado falso o la hizo fallar, y qué señal lo habría detectado.
6. Veredicto honesto en tres niveles: adoptar tal cual, adoptar con límites (di cuáles y la regla de «recarga o reconstruye»), o descartar. Con los números reales, no los del artículo. Si adoptar, propón el texto exacto para el CLAUDE.md de Yala (no lo edites tú) y un encargo de adopción con su `toca:`.

## Cómo trabajar
- Seguimiento: escribe avance (qué midió, qué falló) cada vez que termines una de las seis partes, y si algo bloquea (InjectionLite no compila con la versión de Xcode, SwiftUI no refresca, falta memoria) avísalo de inmediato en vez de insistir; no te quedes esperando más de 3 min sin escribir. No hay que forzar un resultado positivo: «no funciona en Yala» con evidencia es un resultado válido.
- Nada de esto toca producción, TestFlight, `1.0`, `2.3` ni `2.3.1`. Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala. Los scripts viven en `scripts/hot-reload/` y se pueden borrar sin dejar rastro en el proyecto.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP. Apaga los simuladores y procesos de recarga al terminar.
- Cualquier ticket nuevo lleva su card.

## Cierre
Cierra sola con /cerrar-total cuando el veredicto esté escrito y el PR en borrador abierto. Deja capturas en `capturas/2026-12-03-hot-reload/` (antes/después de los ajustes y de los casos que fallan) y lístalas en el cierre. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»). El informe, con la matriz y los tiempos en tablas compactas, va como Página (artifact visual).

## Paso 0 (Frank, 3-dic 14:05, auto-contestado)

- **Base:** la rama nació en `main`; se movió a `origin/2.4` con `reset --keep` antes del primer cambio.
- **Máquina:** Mini (16 GB RAM, 10 núcleos, ~16 GB libres de disco). Un solo simulador, iPhone 17 Pro. El disco obliga a una sola DerivedData por variante y a borrarla al acabar.
- **Motor:** InjectionLite **3.0.3** (`a74f69ec`, 10-nov-2026), fijado por tag en el `Package.swift` del shim con `exact:`.
- **Montaje:** el dylib se construye como paquete Swift aparte en `scripts/hot-reload/shim/` y se inyecta con `SIMCTL_CHILD_DYLD_INSERT_LIBRARIES`. No se toca `Yala.xcodeproj`; las banderas van por línea de comandos.
- **Refresco de SwiftUI:** primero se intenta desde el dylib (sin tocar la app). Si no alcanza, se dice y se mide qué haría falta; no se añade código a la app sin decirlo.
- **Esquema y datos:** `Yala Dev` (Debug-Dev) con `-uitest -uitest-seed-marketing`, que trae datos de demo sin nube.
- **Capturas** en `capturas/2026-12-03-hot-reload/`; los 5 ajustes visuales del flujo de agente se revierten y no van a ningún PR.
- **PR en borrador hacia `2.4`, sin auto-merge**: lo pide el encargo y manda sobre el modo cola.
