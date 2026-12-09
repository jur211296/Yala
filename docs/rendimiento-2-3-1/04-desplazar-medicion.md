# Tirones 2.3.1 · 4 — Desplazar: qué se recalcula en cada cuadro (5-dic-2026)

Encargo: [`encargos/04-desplazar-a-60-cps.md`](encargos/04-desplazar-a-60-cps.md). Informe de la serie: [`README.md`](README.md),
causa 3.

## Cómo se midió

- iPhone 14 (iOS 27.2.1), Yala Dev en `Release-Dev` optimizado con `DEBUG` encendido solo en el target Yala (para la
  semilla; puesto en la línea de comandos alcanza a los paquetes y el compilador se cae en `IssueReporting`, medido).
- `-uitest -uitest-skip-onboarding` sobre la semilla `-uitest-seed-volumen` (3.101 registros). `-uitest` usa su propio
  almacén (`YalaModel-UITest`, sin nube): lo que otra sesión siembre en el almacén de staging del teléfono no entra.
- **Inventario por vista**: plantilla SwiftUI de Instruments lanzando la app desde Instruments (adjuntarse a la app ya
  abierta deja las tablas vacías, y en el simulador el instrumento no registra nada: medido). Cuatro lanzamientos del
  Panel, ventana de 6,5 s. Las actualizaciones se atribuyen al primer tipo de Yala de su jerarquía de vistas.
- **Fluidez**: plantilla Animation Hitches, todos los procesos, gestos con `device-mcp-cli`. El perfil de tiempo del
  sistema queda sin símbolos: en la Max hay símbolos de iOS 27.2 y el teléfono está en 27.2.1.

## Lo que se recalcula al desplazar el Panel

| | Actualizaciones de SwiftUI por cuadro | Tiempo de SwiftUI en 6,5 s |
|---|---|---|
| Hoy | ~890 | 623 ms |
| Lectores del Duo apagados en el iPhone (este PR) | ~999 | 724 ms |
| Experimento: controles del contenido en gris sólido | ~151 | 375 ms |
| **Final (este PR): superficie blanca con sombra suave, sin vidrio** | **~126** | **310 ms** |

Hoy, por pieza (vidrio y geometría, por cuadro): el «?» de cada widget (`WidgetHelpCircleLabel`) ~129 de vidrio y ~10
de geometría; vidrio bajo los lectores del pliegue (`VerticalFoldReader`) ~64 y su geometría ~7; chips de cuentas
(`PointerHighlightModifier`, que envuelve cada chip) ~51; la barra y las pestañas (`SceneRoot`, fuera del contenido)
~47; la píldora «Hoy» de la tendencia ~17. Por tipo: `GlassEntryLayout` ~151, `View Transform` ~77, `GeometryReader`
~19, y nueve piezas internas del vidrio a ~18 cada una (una por vidrio del contenido).

**Lectura**: el vidrio de los controles que viven dentro del scroll se recalcula en cada cuadro porque se mueve con
el contenido. Quitarle solo el `.interactive()` no basta (medido en la sesión anterior); con relleno sólido desaparece
casi entero. Apagar los lectores del Duo quita su geometría por cuadro, pero el total queda dentro del ruido entre
corridas.

## Fluidez

En Yala Dev el Panel ya va a 53-57 cps al lanzarlo con el dedo (hilo principal al 33-36 %), y ninguna opción lo cambia
de forma medible: las corridas de una misma opción varían más que las opciones entre sí. Estadísticas mantiene el hilo
principal al 54-58 % en las tres. Dos trampas del método, medidas:

- Contar superficies mostradas cuenta como «cuadro perdido» cada pausa del contenido (entre dos gestos, o al final de
  un arrastre lento, donde iOS no pinta cuadros nuevos porque nada cambia). La medida válida es la tabla `hitches`:
  solo cuenta los cuadros que se esperaban y llegaron tarde.
- Con arrastres suaves el Panel casi no da tirones ni hoy (0-8,5 ms de tirón por segundo); la meta de 58 cps hay que
  medirla con lanzamientos, que es como desplaza una persona.

Los 37-40 cps con la cuenta real vienen sobre todo de las causas 1 y 2 del informe (recálculos y ciclo de la nube),
que llevan otras sesiones.

## Qué cambió en este PR

- `readsVerticalFold`, `staysOutOfVerticalBar` y `fadesTowardVerticalBar` leían su marco en `.global` en cada cuadro
  del desplazamiento aunque no hubiera pliegue ni barra vertical (el iPhone). Ahora miden en un fondo condicional: solo
  con pliegue o con barra, y sin cambiar la identidad del contenido al plegar el Duo. Pin:
  `YalaTests/Rendimiento231/GeometriaPorCuadroCableadoTests` (mutante: sin el arreglo, cae).
- Agrupar los vidrios en un `GlassEffectContainer` no movió los cps en la medición; no se aplica.

## La decisión de Jürgen (5-dic-2026, 09:12): opción B

Relleno sólido en los botones que viven dentro del contenido que se desplaza; la barra de arriba, la de pestañas y el
«+» siguen de vidrio. Opciones que vio, con capturas y medición: A dejarlo, B gris sólido, C relleno de tarjeta, D B en
oscuro y C en claro (artifact «Vidrio al desplazar el Panel»).

El tono, en una segunda vuelta con capturas: el gris translúcido le pareció «demasiado gris» y un tinte morado, no.
Eligió (variante A, con su referencia de otra app) la superficie de tarjeta del tema —blanca en claro— sin borde y con
sombra suave difusa; en oscuro, una superficie un 12 % más clara que el fondo, el tono medido del vidrio de antes
(`#383A7E` sobre `#1F205A`). La variante B, igual con el contorno fino de las tarjetas, quedó descartada. La sombra es
de estilo de relleno, como la de las tarjetas, y no cambia al desplazar: medido con la versión final en el iPhone 14, ~126 actualizaciones por cuadro (−86 %) y 310 ms de SwiftUI en 6,5 s (−50 %).

Aplicado con una sola pieza, `contentControlFill` (`Yala/App/DesignSystem/ContentControlFill.swift`), en las piezas
compartidas para que no haya dos estilos: el «?» de widgets y héroes (`WidgetHelpCircleLabel`), la píldora de período
(`PeriodSelectorLabel`: Panel, Estadísticas, Registros, Presupuestos, Compartido), los chips de filtro
(`FilterChipView`), las cabeceras de sección (`PanelSection`, `CollapsibleSectionHeader`), los chips de cuentas, el
botón de diseño de las tarjetas, el «?» de la nota de salud, «Hoy», los chips rápidos de Registros y las flechas de
período de Estadísticas. Pin: `YalaTests/Rendimiento231/ControlesDelContenidoSinVidrioTests`.

Quedan con vidrio, sin medir: controles propios de Grupos (saldos, miembros), de Informes (agrupación, comparativa,
flujo de caja) y de los formularios de Planificación, y los avisos del Panel. Si se quieren igual, es otro lote.
