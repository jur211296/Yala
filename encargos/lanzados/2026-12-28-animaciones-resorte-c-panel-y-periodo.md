Yala
# Animaciones expresivas de 2.4: abrir el Panel, cambiar de período y la píldora
---
card: YAL-790
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/ciclo-dia-de-pago-presupuestos-avisos-informes, Yala/lote-cifras-aproximadas-y-permisos, Yala/ofertas-pro-banda-y-codigo
toca: Yala/App/DesignSystem/Movimiento/, Yala/App/Views/Panel/PanelView.swift, Yala/App/Views/Panel/PanelFilterAndWidgetsSection.swift, Yala/App/Views/Panel/CategoriesPieWidget.swift, Yala/App/Views/Panel/Components/PanelSmallBarRow.swift, Yala/App/Views/Panel/TopCategoriesWidget.swift, Yala/App/Views/Panel/TuGastoDelMes/TuGastoDelMesWidget.swift, Yala/App/Views/Shared/AmountText.swift, Yala/App/Views/Shared/SegmentedPills.swift, Yala/App/Views/Statistics/CategoriesTabView.swift, Yala/App/Views/Statistics/DetailContainerView.swift, YalaTests/MovimientoPanel/, tickets/done/2026-12-27-animaciones-resorte-c-panel-y-periodo.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Depende de `Yala/ciclo-dia-de-pago-presupuestos-avisos-informes`. Si su PR todavía está abierto y necesitas su código, parte de su rama `encargo/2026-12-27-ciclo-dia-de-pago-presupuestos-avisos-informes` y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge. También va después de `Yala/lote-cifras-aproximadas-y-permisos` y `Yala/ofertas-pro-banda-y-codigo`, que tocan el Panel.

Jürgen eligió la opción **C completa** (expresiva) para las animaciones de resorte (YAL-29, t2581u-5). No es la B.
- Propuesta: `tickets/done/maquetas-animaciones-resorte.md` (PR #1721). Artifact: https://claude.ai/artifact/JjKMQbPGTPNmuqp92jAmBq. Video de referencia: https://x.com/salungprastyo/status/2113100863304855896. La maqueta (parche y capturas) está en la Mini, en `~/Claude/entregas/Yala--maquetas-animaciones-resorte/`. Si corres en la otra máquina, léela por `ssh mini` o cópiala a tu carpeta temporal. Es solo referencia: no subas el parche de la maqueta.
- C: abrir el Panel en cascada desde más abajo, con desenfoque; guardar un gasto hace que vuele hasta su fila; cambiar de período rueda las cifras dígito a dígito, con más rebote; abrir un presupuesto expande la tarjeta y vuelve; tocar el + hace saltar las opciones; la píldora se mueve en 0,5 s con rebote.
- Con «Reducir movimiento» todo queda como la app de hoy.

Primera de dos piezas. La segunda hace guardar un gasto, abrir un presupuesto y tocar el +.

## Qué se pide

1. Crea la base común de movimiento en `Yala/App/DesignSystem/Movimiento/` con los resortes y tiempos de C, respetando «Reducir movimiento».
2. Abrir el Panel: cascada de C desde más abajo, con desenfoque. Quita el hueco vacío de unas 4 décimas bajo el saldo que tenía la maqueta entre el esqueleto y la primera tarjeta.
3. Cambiar de período: cifras dígito a dígito con el rebote de C y barras que cambian.
4. **Corrige el cruce de nombres:** al cambiar de período, las filas que cambian de sitio no deben pisar sus nombres ni un instante. Compruébalo cuadro a cuadro en una grabación.
5. Píldora: 0,5 s con rebote.
6. Las animaciones no deben frenar las pruebas de interfaz existentes; si hace falta, desactívalas en el modo de pruebas de interfaz salvo en las que las prueban.
7. Pruebas en `YalaTests/MovimientoPanel/` y videos cortos del simulador. Nota en `tickets/done/2026-12-27-animaciones-resorte-c-panel-y-periodo.md`.

## Diseño

- **Mobbin (regla de Jürgen del 17-dic):** antes de construir la interfaz, busca en Mobbin cómo resuelven otras apps este mismo patrón y cita de 2 a 4 referencias concretas (app y qué tomas de cada una) en el artifact de cierre.
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas).
- Textos nuevos en español neutro latinoamericano y en los 16 idiomas, en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.

## Qué NO hay que tocar

- No cambies cifras, cálculos ni la disposición de las pantallas.
- No mezcles con la opción B.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Los tres momentos se ven como C y, con «Reducir movimiento», como hoy.
- En la grabación del cambio de período ningún nombre se superpone.
- Pruebas de `YalaTests/MovimientoPanel/` en verde.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. No esperes el CI ni el merge de ningún otro PR. Justo antes de abrir tu PR, `git fetch` y un solo rebase sobre `origin/2.4`, y build/simulador una vez después.
- Confirma primero que cada punto sigue vigente en `origin/2.4`; si alguno ya está resuelto, no lo rehagas y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (ni Co-Authored-By de IA); el hook la rechaza.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- **Simuladores:** tienes permiso explícito para usar un segundo simulador si lo necesitas (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado: si está ocupado, sigue con otra cosa o con un simulador. En el iPhone 14 solo Debug-Dev con `test@yala-app.pe`; nunca datos reales, producción ni el iPhone personal de Jürgen. Apaga y limpia los simuladores que enciendas.
- Al lanzar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. El cierre lo enlaza.

## Cierre

Modo `cierra-sola`: con el trabajo completo, termina con `/cerrar-total`, deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Si en modo nocturno surge algo vital, preserva el trabajo con checkpoint recuperable y deja la card en «Espera decisión», sin dar por completo lo incompleto. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · ¿Cabe en un PR?** → Sí: una base común y diez vistas del `toca:`.

**D1 · ¿Cómo se evita que los nombres se pisen al cambiar de período?** → La fila que conserva su puesto hace rodar su cifra; la que cambia de puesto no viaja: la vieja se va en el acto y la nueva entra con el resorte en su puesto.
Por qué: así dos nombres nunca comparten sitio, ni un cuadro. Alternativa descartada: que viajen con fondo opaco, porque una taparía el nombre de la otra.

**D2 · ¿Cómo se quita el hueco vacío al abrir?** → La primera tarjeta visible entra sin espera mientras el esqueleto todavía se está yendo, y la opacidad de cada bloque llega antes que su movimiento.
Por qué: el hueco era la suma de una espera de 60 ms, el turno de bloques que casi nunca salen y la opacidad atada al resorte.

**D3 · ¿Dónde ruedan las cifras dígito a dígito?** → En las cifras que hoy ya ruedan (`animatesValue`), en los widgets del Panel y en las páginas de Estadísticas menos Registros.
Por qué: una lista de cientos de filas no debe cargar una rueda por dígito. Alternativa descartada: todas las cifras de la app, como en la maqueta.

**D4 · ¿La rueda cambia el texto en reposo?** → No. En reposo se pinta el mismo `Text` de hoy; la rueda sale solo mientras gira y respeta el encogido de las cifras largas.
Por qué: «no cambies la disposición de las pantallas».

**D5 · El hero de Estadísticas sale en esqueleto al cambiar de período, y eso impide que ruede.** → Se queda la cifra y rueda solo si la última pasada de cálculo fue corta; con datos pesados sigue el esqueleto. Resumen sigue siempre como hoy.
Por qué: ese esqueleto corrige un bug (cifras viejas segundos bajo el rótulo nuevo) y quitarlo del todo lo devolvería. Un temporizador no sirve: el cálculo bloquea el hilo principal y no llegaría a sonar.

**D6 · La dona** → Se sigue reconstruyendo con cada dato y entra con el resorte. No se interpola.
Por qué: el código dice que interpolarla provocaba cierres. Alternativa descartada: la de la maqueta, que la interpolaba.

**D7 · ¿Cuándo se ve la cascada?** → Una vez por arranque, al terminar la carga con el Panel delante. Volver a la pestaña no la repite.

**D8 · Pruebas de interfaz** → Con `-uitest` todo queda como hoy; `-uitest-movimiento` lo enciende para grabarlo o probarlo.

**D9 · (tras grabarlo) El cálculo congelaba las ruedas a medio giro.** → En Distribución, al cambiar de período, la pasada va por tramos, con la función que ya usa la primera entrada. Las cifras son las mismas.
Por qué: de una vez ocupaba el hilo principal ~0,6 s justo cuando arrancaba el movimiento. Alternativa descartada: retrasar el cálculo, que dejaba el saldo viejo más rato.

**D10 · (tras grabarlo) El esqueleto del Panel espera a las cifras, con tope de 0,5 s.** → Se quita cuando ya están calculadas y no al terminar la carga.
Por qué: la causa grande del hueco no eran los turnos, sino el primer cálculo, que corría con el esqueleto ya quitado.

**D11 · (tras grabarlo) La píldora es una sola cápsula y rebota contra la pared del carril.** → No se sale del borde.
Por qué: con una por opción se transparentaba a mitad de camino y el rebote no se veía.

**D12 · Fuera del `toca:`** → `NeedTrendWidget` (una línea: sus barras se llenan como las de al lado), `TabImplicitAnimationsWiringTests` (la línea que fijaba la curva vieja de la píldora), `ContentTransitionsWiringTests` y `ArreglosFinde23TextosTests` (el texto exacto de cuándo se quita el esqueleto del Panel), la regla de animación y la cobertura.
