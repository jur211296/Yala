# Recarga en caliente de Swift en Yala — prueba y veredicto (3-dic-2026)

Prueba de InjectionLite como atajo para verificar cambios de interfaz sin recompilar. Medido en la
**Mini** (16 GB, 10 núcleos, Xcode 27.2), simulador iPhone 17 Pro, `Yala Dev` (Debug-Dev) con datos
de `-uitest-seed-marketing`, base `origin/2.4`. Las cifras del artículo de origen no se usan: todo
lo de aquí está medido, salvo lo marcado como inferido.

> **Adoptado en 2.3.1 (4-dic-2026).** El ayudante de refresco vive en `Yala/App/Debug/HotReloadRemount.swift`
> (solo `#if DEBUG`), el banco de `hr.sh` en `qa/scripts/hot-reload-test.sh` y la regla de uso en el `CLAUDE.md`.
> Lo que sigue es el informe de la prueba del 3-dic, sin tocar.

**Veredicto: adoptar con límites.** La recarga es rápida (≈2 s) y fiel (la pantalla recargada coincide
píxel a píxel con la reconstruida), pero **solo si la app lleva un ayudante de 15 líneas en `#if DEBUG`**,
porque SwiftUI no repinta lo que ya está en pantalla. Y solo para cambios de valor dentro de una
función: añadir o quitar un modificador tumba la app. Detalle en «Veredicto».

## Montaje

| Pieza | Dónde | Qué hace |
|---|---|---|
| Motor | InjectionLite **3.0.3** (`a74f69ec`, MIT, un mantenedor) | Fijado con `exact:` en `scripts/hot-reload/shim/Package.swift`; sus dependencias, en `Package.resolved`. |
| Shim | `scripts/hot-reload/shim/` | Un único dylib de simulador (motor + shim). Log JSON por evento, píldora con tiempo o error, estrategias de repintado. |
| Banderas | `hr.sh build` | `OTHER_LDFLAGS=-Xlinker -interposable`, `EMIT_FRONTEND_COMMAND_LINES=YES`, `COMPILATION_CACHE_ENABLE_CACHING=NO`, `-resultBundlePath`. Por línea de comandos: `Yala.xcodeproj` no se toca. |
| Inyección | `hr.sh launch` | `SIMCTL_CHILD_DYLD_INSERT_LIBRARIES`; vigila solo el worktree y su DerivedData. |
| Espera | `hr.sh wait <archivo>` | 0 recargó · 1 no compiló (con `archivo:línea`) · 2 sin recarga · 3 la app murió · 4 no cambió nada. |

**Ni el motor ni el shim llegan a la app.** `otool -L` y `nm` sobre los binarios de Debug-Dev (con
banderas), Release-Dev (beta) y Release: ningún `LC_LOAD_DYLIB` hacia `YalaHotReload` ni símbolos de
InjectionLite (tabla «Binarios»).

Tres arreglos sobre el montaje del artículo, los tres medidos:

1. **El calentamiento no basta con `touch`.** El motor solo atiende eventos «modificado» o «renombrado»;
   y su retroceso de eventos no llega a un build de minutos. Hay que **renombrar el log de build en su
   sitio** tras lanzar, o el primer guardado falla con «Logs dir not initialised».
2. **Xcode borra los logs viejos** (se quedan ~6) y un build incremental solo trae los comandos de lo que
   recompiló. Sin el comando de un archivo, el motor **recompila el módulo entero: 153 s, y luego no
   carga nada**. `hr.sh build` antepone cada log a un acumulado fuera de DerivedData y lo deja en
   `Logs/Build` con fecha antigua. Con eso, el mismo archivo recargó en 6,9 s.
3. **«Reloaded» miente tres veces.** Se añadieron tres señales al script de espera: proceso vivo 1,5 s
   después (salida 3), 0 símbolos reenlazados (salida 4) y `dlopen` fallido (salida 1).

## Ayudante de refresco: no se puede sin tocar la app

El motor sí sustituye las funciones (`Interposed … FXPnLCard.body.getter`), pero **SwiftUI no vuelve a
evaluar un `body` ya montado**. Desde el dylib se probaron 3 estrategias y un volcado de métodos privados:

| Estrategia (en el dylib) | Resultado |
|---|---|
| `layout`: `setNeedsLayout`/`setNeedsDisplay` en todas las vistas (la del artículo, UIKit) | No repinta |
| `traits`: alternar el estilo de la ventana y devolverlo | No repinta |
| `reroot`: quitar y volver a poner el controlador raíz | No repinta |
| `dump`: métodos ObjC de `_UIHostingView` | Ninguno invalida el grafo entero |

Lo inyectado **solo aparece cuando SwiftUI reconstruye la vista**: al cerrar y reabrir una hoja salió el
padding nuevo. Cambiar de pestaña o alternar «ocultar montos» no bastó para la tarjeta del Panel.

La solución mínima medida es **dentro de la app**, y por eso no se commitea en esta prueba: un
`ViewModifier` en `#if DEBUG`, en un archivo aparte, que remonta la raíz con `.id(tick)` al recibir
`INJECTION_BUNDLE_NOTIFICATION`, y 3 líneas en `YalaApp.swift`. Se probó solo en local y se revirtió.
Con él, el Panel repinta en ≈2 s. Su precio: **cada recarga remonta la pantalla** (se cierra la hoja,
el scroll vuelve arriba, la navegación vuelve a la raíz). Los datos de SwiftData no se pierden.

## Tiempos (mediana de 3, Mini)

| Medida | Repeticiones | Mediana |
|---|---|---|
| Compilación en frío **sin** banderas | 213 · 216 · 214 s | **214 s** |
| Compilación en frío **con** banderas | 278 · 189 · 218 s | **218 s** (+2 %) |
| Recarga, **primer** guardado de un archivo | 2,9 · 4,5 · 2,3 · 1,1 · 2,0 · 2,8 s (6 archivos) | **2,6 s** |
| Recarga, `PanelViewModel` (4.500 líneas) | 6,9 · 4,6 s | — |
| Recarga, guardados **siguientes** del mismo archivo | 2,0 · 1,6 · 1,7 · 1,6 s | **1,7 s** |
| Ciclo normal · Panel (tarjeta FX) | 75 · 72 · 72 s | **72 s** |
| Ciclo normal · hoja «Efecto del tipo de cambio» | 75 · 98 · 91 s | **91 s** |
| Ciclo normal · hoja «Tu salud financiera» | 77 · 77 · 120 s (+1 intento perdido) | **77 s** |

«Ciclo normal» = compilar incremental (≈64 s siempre) + instalar + relanzar + volver a la pantalla. La
navegación varía (8-56 s) porque la app no acepta toques durante unos segundos tras arrancar.
«Recarga» = desde guardar hasta el evento `reloaded`; con el ayudante, el repintado es inmediato.
La rep. 1 con banderas (278 s) coincidió con la máxima presión de memoria; sin ella, el sobrecoste es ruido.

**Recursos de la Mini** (muestreo cada 5 s): compilar en frío, CPU mediana 100 % con y sin banderas;
recargar, 18 % (reposo: 21 %). La memoria estuvo al tope toda la sesión (15 GB usados y 14,6 GB de
swap ya antes de empezar) y la recarga no la movió. Disco: DerivedData propia 2,9 GB + caché de
paquetes 3,6 GB.

## Matriz de casos

Con el ayudante en local. «Estado» = qué conserva la pantalla tras la recarga.

| Caso | Resultado | Estado | Tiempo |
|---|---|---|---|
| Espaciado en una vista (`DS.Spacing.xxs`→`xl`) | Recarga | Sin ayudante no se ve hasta reconstruir la vista; con él se ve, y remonta | 1,6-2,9 s |
| Color del mismo tipo (`Color.secondary`→`Color.orange`) | Recarga | Remonta | 1,8 s |
| Fuente (`headline`→`title`) | Recarga | Remonta | 1,7 s |
| Texto fijo en código | Recarga | Remonta | 1,7 s |
| Cadena del catálogo (`es.lproj/Localizable.strings`) | No recarga | — | Timeout: reconstruir |
| Cuerpo de método en `@Observable` (`PanelViewModel`) | Recarga (255 símbolos, barre instancias) | Remonta; los datos siguen | 6,9 s |
| Lógica (`FXPnLLogic.shouldPresent`) | Recarga | Remonta | 1,7 s |
| **Añadir un modificador** (`.border`) | **Recarga y la app muere** | — | Salida 3 |
| **Propiedad guardada** nueva en una vista | **Recarga y la app muere** | — | Salida 3 |
| Caso de enum nuevo | No compila si el archivo tiene un `switch` exhaustivo; si compila, recarga, pero **solo ese archivo conoce el caso** | Mal estado posible | Salida 1 / 2,8 s |
| Firma (parámetro con valor por defecto, llamadas en el mismo archivo) | Recarga | Remonta | 1,7 s |
| Firma con llamadas en otros archivos | Inferido, no medido: esos archivos siguen llamando a la función vieja | Mal estado | — |
| Vista genérica (`WidgetInfoButton<Preview>`) | Recarga | Remonta | 2,6 s |
| Archivo compartido con widgets (`WidgetAmountSplitter`) | **Compila con el comando del target de widgets** y no cambia nada en la app; los widgets, en su proceso, tampoco | Sin efecto | Salida 4 |
| Archivo de la extensión Share | No carga (`dlopen`: símbolo no encontrado) | Sin efecto | Salida 1 |
| Letra máxima tras recargar | El cambio se mantiene y la pantalla no se rompe | — | — |
| Modo oscuro / claro tras recargar | No aplica: el modo del simulador no cambia el tema de Yala, que es propio de la app | — | — |
| Hoja abierta durante la recarga | Sin ayudante: queda abierta con lo viejo. Con él: se cierra | Se pierde | — |
| Scroll del Panel a mitad | Con ayudante vuelve arriba | Se pierde | — |
| Dos worktrees (mismo archivo editado en otro) | **0 eventos**: no se recargan entre sí | — | — |
| Error de compilación (extra) | No recarga; `FXPnLCard.swift:56: cannot find 'nada' in scope`; la app sigue con lo anterior | Intacto | 1,8 s, salida 1 |
| Revertir con `git checkout` (extra) | También recarga: vuelve a lo anterior | Remonta | 1-4 s |
| Archivo sin comando en los logs recientes (extra) | Sin el log acumulado: recompila el módulo 153 s y no carga | — | Arreglado |
| Toques justo tras lanzar o remontar (extra) | `axe` pierde los primeros toques durante 6-8 s | — | — |

## Flujo de agente (5 ajustes reales, descartados)

Anillo de salud (espaciado), subtítulo de salud (fuente), separación de los chips de cuenta, icono
de la tarjeta FX (espaciado) y el ojo de «ocultar montos» (tamaño). Cada uno: guardar →
`hr.sh wait` → captura.

| | Recarga | Reconstruir |
|---|---|---|
| Guardar → captura, por ajuste | 4,2 · 3,1 · 5,0 · 3,9 · 6,0 s (incluye 1,5 s de comprobar que la app sigue viva) | ≈72 s (ciclo del Panel) |
| Los 5 | **22 s** | ≈6 min uno a uno; 79 s una sola vez al final |
| ¿Fiel? | La pantalla recargada y la reconstruida difieren en **1.824 píxeles (0,06 %)**: solo el reloj | — |

Ningún «Reloaded» de estos 5 dejó la app en estado falso. Los tres que sí lo hicieron en la matriz
(modificador, propiedad guardada, archivo de widgets) los detecta ahora el script de espera; antes de
añadir esas señales, salían como «✓ recargó».

## Binarios

Compilados para simulador desde el árbol limpio (sin el ayudante local). Control: los mismos `nm`
sí encuentran los símbolos de la app (`FXPnLCard`: 483 en Debug-Dev, 436 en las otras dos).

| Binario | Build | `otool -L`: YalaHotReload o Injection | `nm`: InjectionLite, InjectionImpl, `yhr_start` | Cadenas del motor en todo el bundle |
|---|---|---|---|---|
| Debug-Dev, con banderas (`Yala` + `Yala.debug.dylib`) | 157 s | 0 | 0 | 0 archivos |
| Release-Dev (beta) | 599 s | 0 | 0 | 0 archivos |
| Release | 582 s | 0 | 0 | 0 archivos |

`Yala.xcodeproj` no menciona «injection» (0 coincidencias): el motor solo existe en
`scripts/hot-reload/shim/` y llega por `DYLD_INSERT_LIBRARIES`.

## Veredicto

**Adoptar con límites**, y solo si se acepta el ayudante dentro de la app. Sin él, la recarga no sirve
para verificar la pantalla que se está mirando, que es justo para lo que la queremos.

- **Por qué sí:** de ≈72-91 s a ≈2-5 s por verificación, fiel al píxel, sin sobrecoste real de
  compilación (+2 %, dentro del ruido) y sin rastro en los binarios.
- **Por qué con límites:** cambiar la forma de una vista (añadir o quitar un modificador o una vista
  hija, una propiedad guardada) tumba la app; y los archivos compartidos con widgets o de otra
  extensión no tienen efecto. El script lo detecta, pero el agente tiene que reconstruir.
- **Riesgos:** un solo mantenedor (versión fijada); InjectionLite depende del formato de los logs de
  Xcode, que ya cambió en Xcode 16.3 y 26.3; la Mini va al límite de memoria.

**Regla «recarga o reconstruye»:**

- **Recarga** cuando el cambio es un **valor dentro de una función** de un archivo de la app: espaciado,
  color o fuente del mismo tipo, texto, condición, lógica, método de un `@Observable`, vista genérica.
- **Reconstruye** cuando: añades o quitas modificadores o vistas; añades una propiedad guardada, un
  caso de enum o cambias una firma que usan otros archivos; tocas catálogos, assets, xcconfig,
  `Package.swift` o macros; el archivo es de widgets, Share o notificaciones, o lo comparten.
- **Reconstruye siempre** si `hr.sh wait` sale con algo distinto de 0, y **antes del gate y del commit**:
  la recarga verifica la vista, no sustituye al build.

### Texto propuesto para el `CLAUDE.md` de Yala (no editado)

```markdown
### Recarga en caliente (solo simulador, opcional)

Para iterar un ajuste visual sin recompilar: `scripts/hot-reload/hr.sh build`, `launch` y, tras cada
guardado, `hr.sh wait <archivo>` antes de capturar. Solo sirve para **valores dentro de una función**
(espaciado, color o fuente del mismo tipo, texto, lógica). Añadir o quitar un modificador o una vista,
una propiedad guardada, catálogos, assets y archivos de widgets o Share **exigen reconstruir**, y `wait`
lo avisa saliendo con algo distinto de 0. Cada recarga remonta la pantalla: vuelve a abrir la hoja.
La recarga no sustituye al build: `/gate` antes de commitear, como siempre. Detalle: `docs/hot-reload-swift.md`.
```

### Encargo de adopción propuesto

```markdown
# Adoptar la recarga en caliente con límites (2.4)
---
toca: Yala/App/Debug/HotReloadRemount.swift, Yala/App/YalaApp.swift, scripts/hot-reload/, docs/hot-reload-swift.md, CLAUDE.md, tickets/
esfuerzo: medium
---
1. Añadir `Yala/App/Debug/HotReloadRemount.swift` (`#if DEBUG`): remonta la raíz con `.id(tick)` al
   recibir `INJECTION_BUNDLE_NOTIFICATION`, y aplicarlo en `YalaApp.windowContent()` dentro de `#if DEBUG`.
   Comprobar con `nm` que Release y Release-Dev no lo contienen.
2. Pasar el acumulado de logs y las tres señales de `hr.sh wait` a un test de shell.
3. Añadir el texto de «Recarga en caliente» al `CLAUDE.md` (propuesto en el informe).
4. Medir una semana: cuántas verificaciones visuales usaron la recarga y cuántas acabaron reconstruyendo.
```
