Yala
# Análisis de rendimiento en el iPhone 14: parpadeos y tirones en Panel, Estadísticas, Registros y más
---
card: YAL-845
escrito: 2026-12-29
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
toca: docs/rendimiento/2026-12-29-iphone14/, tickets/done/rendimiento-iphone14-animaciones.md, tickets/backlog/2026-12-29-rendimiento-lote-1.md, tickets/backlog/2026-12-29-rendimiento-lote-2.md, tickets/backlog/2026-12-29-rendimiento-lote-3.md, tickets/backlog/2026-12-29-rendimiento-lote-4.md, tickets/backlog/2026-12-29-rendimiento-lote-5.md, tickets/backlog/2026-12-29-rendimiento-lote-6.md, Yala/App/DesignSystem/Movimiento/EntradaPanel.swift, Yala/App/DesignSystem/Movimiento/CifraRodante.swift, Yala/App/DesignSystem/Movimiento/RelevoDeFilas.swift, Yala/App/DesignSystem/Movimiento/VueloDelGasto.swift, Yala/App/DesignSystem/Movimiento/AperturaDePresupuesto.swift, Yala/App/DesignSystem/Movimiento/SaltoDeOpcion.swift, Yala/App/DesignSystem/Mascota/MascotaGota.swift
---

## Contexto

Escrito el 2026-12-29 a las 18:22 (hora de Lima). Trabaja sobre `origin/2.4`. Es para la versión 2.4, con prioridad alta. Card YAL-845.

Jürgen dijo el 29-dic-2026 a las 18:18 (hora de Lima): «¿Puedes meter en cola una sesión que utiliza el iPhone catorce conectado para hacer un análisis de eficiencias como hicimos hace un tiempo? Porque estoy sintiendo un poco de lentitud en algunas zonas de la app. Hay que verificar el panel, hay que verificar estadísticas, hay que verificar registros, entre otros, para verificar que las nuevas animaciones que hemos metido no estén generando pestañeos o laggeos en algunas vistas.»

### Análisis anteriores y línea base

- **26-nov-2026**, PR #1190, «Diagnóstico: calor y scroll lento al volver a Yala, medido en el iPhone 14»: https://github.com/jur211296/Yala/pull/1190. Informe, datos y scripts en `docs/qa/rendimiento-iphone14-2026-11-26/README.md`. Después se hicieron nueve lotes de eficiencia, hasta el PR #1221 (29-nov, hora de Lima), con su antes y después en `despues-eficiencia-*/README.md`.
  - Método: Yala Dev (`com.jurgenschmidt.yala.dev`) en `Release-Dev` optimizada, con `DEBUG` activado temporalmente solo en la copia de perfilado. Almacén de pruebas `YalaModel-UITest` con 16.004 movimientos, abierto con `-uitest -uitest-skip-onboarding` sin reset. Instruments y xctrace lanzando la app (Time Profiler, os_signpost, Hitches, Thermal State, SwiftUI, Activity Monitor, Power Profiler). Scroll con `device-mcp-cli swipe` por coordenadas, porque consultar la accesibilidad en cada gesto infla la CPU. Los guiones de esa carpeta usan el mismo iPhone 14 de pruebas.
  - Línea base: al inicio, volver a Yala dejaba el hilo principal al 100 % durante 16-25 s; en reposo gastaba 35-38 % por una animación infinita; memoria de 238 a 363 MiB en 5 ciclos. En la pasada final del lote 6 (27-nov): al volver, 0 s bloqueado y 1,2-2,9 s de CPU en 36 s; reposo 0,0-0,3 %; memoria estable en unos 108-110 MiB; pasadas fuera de pantalla por fotograma durante el scroll, mediana / máximo: Panel 31 / 64 y Registros 18 / 41. El lote 5 (26-nov) dejó, además: Estadísticas Resumen 19 / 22 y Tendencias 34 / 66.
- **5 y 6-dic-2026**, diagnóstico de toda la app de 2.3.1, PR #1334: https://github.com/jur211296/Yala/pull/1334, en `docs/rendimiento-2-3-1/README.md`. Verificación posterior, PR #1348: https://github.com/jur211296/Yala/pull/1348, en `docs/rendimiento-2-3-1/verificacion/README.md`.
  - Métricas: cps (cuadros mostrados por segundo mientras hay movimiento; meta 60, el iPhone 14 es de 60 Hz), congelamientos del hilo principal (más de 50 ms), peor congelamiento, tiempo de entrada, CPU del hilo principal y estado térmico. Semilla de pruebas `-uitest -uitest-seed-volumen` (3.100 registros). Sembrar durante el arranque tardaba demasiado y iOS cerraba la app.
  - Línea base después de los arreglos (6-dic, dos pasadas): desplazar el Panel 39,5-43 cps; desplazar Registros 57-58 cps; entrar en Registros 649-1118 ms; desplazar Estadísticas Resumen 53-58,5 cps; entrar en Estadísticas Resumen todavía congelaba unos 1,2 s y Distribución unos 0,8 s; entrar en Presupuestos, congelamiento de unos 0,3 s; entrar en Flujo de caja, unos 0,65 s; Compartido, 37-38 cps; volver del segundo plano, 4-7 congelamientos en 3 s; cambiar entre Panel y Registros, 0,12-0,21 s; reposo 1,2-1,3 % de CPU.
  - Esa medición de diciembre usó en parte la cuenta real de Jürgen. Toma solo sus cifras agregadas como referencia: **esta vez no uses datos reales**.
- Arreglos posteriores que conviene verificar: PR #1509 (16-dic, miles de registros sin congelar), PR #1651 (22-dic, Resumen de Estadísticas por tramos), PR #1719 (26-dic, guardar en una cuenta con 20.000 movimientos) y PR #1733 (28-dic, guardado más ágil).
- Lee también `.claude/rules/diseno/animacion-y-fluidez.md`.

### Cambios recientes sospechosos (hipótesis, no causas comprobadas)

- **Animaciones de resorte del 28-dic**, `Yala/App/DesignSystem/Movimiento/`:
  - PR #1741: al abrir el Panel, las tarjetas entran en cascada, primero desenfocadas, y se llenan las barras; al cambiar de período ruedan las cifras y rebotan las barras; la píldora de los selectores rebota. No se había probado en un iPhone físico.
  - PR #1742: el gasto guardado vuela a su fila en Últimos registros, el presupuesto se expande hasta su detalle y las opciones del «+» saltan una tras otra.
  - PR #1765 (28-dic): la cifra grande de Estadísticas espera atenuada y rueda al cambiar de período.
- **Mascota, la Gota**: PR #1487 (componente y ayuda), #1494 (presupuestos, estadísticas, hitos), #1497 (íconos de ayuda), #1604 (la Gota que habla y la Gota viva), #1608 (habla en cada pestaña), #1654 (flota separada del «+»), #1655 (Salud financiera, Grupos y Estadísticas), #1732 (esconderla empujándola al borde derecho) y #1754 (aviso de que se puede esconder y dejarla a cualquier altura). Revisa sobre todo si sigue animándose en reposo o cuando su pantalla no se ve, como pasó en noviembre.
- **Rediseños**: PR #1435 (11-dic, vista Más con dos accesos grandes arriba y secciones en filas) y #1748 (28-dic, Cuotas y Metas en Más y Planificación); #1427 (Cuentas 2.4 y widget «Tu gasto del mes»); #1574 (Bandeja con tarjetas y deslizar con color); #1674 (abanico del «+»).
- **Liquid Glass**: el tema por defecto usa cristal. En diciembre, Liquid Glass y `GeometryReader` causaban la mayoría de las actualizaciones de SwiftUI al desplazar (unos 67.000 por segundo), y el PR #1341 quitó vidrio del contenido. Comprueba que no volvió a ponerse dentro de filas y tarjetas que se desplazan. También PR #1464 (campos en Oscuro y Liquid Glass).
- **Transiciones y cambios de hoy**: cambios entre pestañas y apertura y cierre de hojas y detalles; cálculos nuevos de la paridad en el Panel y Estadísticas del 29-dic (por ejemplo #1776 y #1780), por si la lentitud viene de cálculos y no de animaciones.

## Qué se pide

1. **Medir en el iPhone 14 real de QA** por DeviceMCP. Jürgen da **permiso explícito** para usar ese iPhone 14 (UDID `00008110-001A35A6267A401E`, conectado por cable a la Mini) por DeviceMCP y un segundo simulador. Tope de 2 simuladores en la Max y 1 en la Mini. Si la sesión corre en la Max, usa la Mini para instalar y trazar por el cable, o anota si alguna medición se hizo por red. Antes de usarlo, mira `python3 ~/.claude/hooks/candado_dispositivo.py estado`; si está ocupado, sigue con otra parte o prepara cosas en el simulador, sin reintentar en bucle. En cada llamada de DeviceMCP indica el dispositivo explícito. Al terminar, libera el teléfono.
2. Usa una build **Release o Profile** de Yala Dev, como la `Release-Dev` de los análisis anteriores; no midas una build Debug. Mide con Instruments o `xctrace`: Animation Hitches, Time Profiler y SwiftUI, y registra los fps. El simulador solo sirve para preparar o reproducir algo; sus cifras no reemplazan las del iPhone.
3. **Datos**: solo datos de muestra o cuenta demo. Reutiliza el almacén `YalaModel-UITest` de 16.004 movimientos si sigue en el teléfono y comprueba que solo contiene datos de prueba; si no, usa `-uitest -uitest-seed-volumen`. Para Compartido, agrega grupos y gastos de prueba solo en el almacén de pruebas. Como referencia principal usa las cifras después de los arreglos de noviembre con 16.000 movimientos y repite la comparación con la semilla de 3.100 si sirve para igualar diciembre; si el tamaño de los datos o las condiciones difieren, dilo junto a la cifra.
4. **Animaciones activas.** Bajo `-uitest`, las animaciones nuevas quedan apagadas salvo que se añada `-uitest-movimiento` (`Yala/App/DesignSystem/Movimiento/Movimiento.swift`). Mide con `-uitest-movimiento` y con Reducir movimiento apagado, y verifica en pantalla que las animaciones se ven. Para saber si una animación es la culpable, compara la misma interacción con y sin esa animación.
5. **Cobertura:** Panel, Estadísticas (todas sus pestañas: Resumen, Tendencias, Distribución y las demás que existan, incluida Comparativa y Registros si siguen ahí), Registros (lista y calendario), Bandeja, Más, Compartido, Cuentas y Presupuestos. Añade una pasada corta por Flujo de caja y Pagos planificados, y el arranque en frío. En cada vista mide la primera entrada y la segunda, el cambio de pestaña, el scroll al inicio y después de cargar, los filtros o cambios de período, y las transiciones para abrir un detalle u hoja y volver. Guarda un movimiento de prueba para ver el vuelo a su fila. Mide también el reposo de 30 s en cada vista y volver a la app desde segundo plano. Repite al menos 3 veces las mediciones principales y reporta la mediana. Anota el estado térmico y deja enfriar el teléfono si sube.
6. **Parpadeos:** además de las trazas, graba las interacciones y revisa los cuadros para detectar parpadeos, esqueletos o pantallas vacías que aparecen un instante, saltos de scroll y contenidos que se rehacen. Revisa las capturas antes de usarlas: pueden mostrar notificaciones personales. No entregues videos sin revisarlos completos.
7. **Comparación:** para cada vista, tabla con la línea base anterior y el valor actual. Si no hay un valor anterior comparable, indícalo y mide la misma interacción con y sin animaciones nuevas; no inventes cifras.
8. **Entregable:** un único **artifact visual de Claude**, en español neutro latinoamericano, con cada vista, sus métricas antes y ahora, capturas reales y su veredicto (bien, mejorable o mal), ordenado para que sea fácil decidir qué arreglar primero. Nada de Markdown ni PDF como entregable para Jürgen. Revisa cada imagen y cada sección del artifact en tamaño de iPhone y en escritorio: sin textos encimados ni cortados, y fiel a lo medido. En `docs/rendimiento/2026-12-29-iphone14/` guarda la copia del artifact, los extractos numéricos y los scripts; las trazas completas `.trace` déjalas fuera del repo.
9. **Cada problema:** indica la causa medida en el código con archivo y líneas, la traza que la demuestra y si está relacionada con alguno de los cambios sospechosos. Crea tickets de arreglo en backlog (estado backlog, sin encolarlos), agrupados en lotes de unas 2 horas y con hasta unos 15 archivos por lote. Cada ticket lleva su prioridad, su `toca:` con archivos concretos y una prueba de cierre medible. Usa los archivos `tickets/backlog/2026-12-29-rendimiento-lote-N.md` del 1 al 6; no crees los que no necesites. Si los problemas no caben en seis lotes, pregunta antes de crear otros archivos.
10. **Arreglos en este mismo PR:** puedes incluir arreglos chicos, seguros y medidos antes y después en el iPhone 14, dentro de los archivos del `toca`, conservando el diseño y «Reducir movimiento». Si un arreglo chico necesita otro archivo concreto, pide ampliar el `toca` solo con ese archivo o déjalo como ticket. Lo grande o lo que cambia el diseño queda como propuesta en un ticket; si propones un cambio visual, usa Mobbin como referencia. Revierte toda la instrumentación temporal y los interruptores de medición que no formen parte de un arreglo.
11. **Entrega.** Actualiza tu rama sobre la base una sola vez antes de abrirlo, y abre un solo PR hacia `2.4` con `Part of YAL-845` en el cuerpo; déjalo en integración automática. Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). No esperes revisiones automáticas ni otros trabajos.
12. **Preguntar, no saltar.** Si algo del encargo no se puede hacer o hay que decidir algo de producto, pregunta con `preguntar-bot`, dando 2 o 3 opciones y tu recomendación; no lo saltes ni lo asumas.

## Qué NO hay que tocar

- No uses datos reales de Jürgen ni de otros usuarios. El iPhone personal de Jürgen NO se usa. No entres en la cuenta real ni copies almacenes con datos reales.
- No desinstales Yala ni Yala Dev del iPhone 14 y no borres datos que no sean del almacén de pruebas.
- La web, `gateway/`, `mcp/`, `marketing/` y los tickets o documentos anteriores.
- No cambies el diseño aprobado, no despliegues nada y no encoles los tickets nuevos.

## Cómo se sabe que está bien

- El artifact visual muestra todas las vistas pedidas, con fps, tirones y congelamientos medidos en el iPhone 14 de QA, la comparación con la línea base y un veredicto.
- Cada cambio sospechoso queda confirmado o descartado con mediciones.
- Cada problema tiene su causa en el código y está arreglado en el PR, con medición antes y después, o incluido en un ticket de backlog con `toca` y prueba de cierre.
- El PR hacia `2.4` solo cambia rutas del `toca` y no contiene datos reales ni trazas pesadas.

## Cierre

Escribe la nota de cierre en `tickets/done/rendimiento-iphone14-animaciones.md` con el enlace al artifact, los principales resultados y los tickets creados. Cierra la card YAL-845 con `tablero cerrar --evidencia <carpeta>`, enlazando el PR y el artifact.

Al empezar y al cerrar, borra el DerivedData de tu worktree y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo trabajo terminó; no toques lo de otras sesiones vivas. En la Mini, limpia primero lo viejo, compila con `xcodebuild -jobs 2` sin simulador encendido, y no solapes compilación, simulador y pruebas. Si falla una limpieza, anótalo en el cierre. Apaga y limpia los simuladores que usaste y libera el iPhone 14.

El resumen de cierre trae las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Termina con `/cerrar-total`.


## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en un encargo?** → Sí, es una auditoría: mide y propone. En este PR solo entran arreglos chicos dentro del `toca:`.
Por qué: el encargo ya reparte lo grande en tickets. Alternativa descartada: partir la medición en dos sesiones, que mediría dos builds distintas.

**D2 · ¿Con qué datos?** → Semilla `-uitest-seed-volumen` (3.100 registros, la de diciembre) como base, y una pasada con unos 16.000 registros para comparar con noviembre.
Por qué: el almacén de 16.004 ya no está en el teléfono (contado hoy: 0 registros); el de hoy está vacío. Alternativa descartada: copiar un almacén con datos reales, que el encargo prohíbe.

**D3 · ¿Qué build?** → `Release-Dev` optimizada de `origin/2.4`, con `DEBUG` encendido solo en la copia de perfilado y un interruptor temporal por animación (`-perf-sin`), también solo en la copia.
Por qué: es el método de noviembre y diciembre, y sin interruptores no se puede culpar a una animación concreta. Alternativa descartada: `-uitest` con y sin `-uitest-movimiento`, que las apaga todas a la vez.

**D4 · ¿Y si el iPhone 14 no está por cable?** → Se empieza ya por Wi-Fi, sin esperar el cable; cada cifra lleva su conexión y su batería, y si se conecta a mitad se distingue desde ese momento (respuesta a la consulta, 29-dic: opción A).
Por qué: al empezar estaba por Wi-Fi, sin cable en ninguna de las dos Macs. Alternativa descartada: esperar el cable sin medir.

**D5 · ¿Qué manda en el veredicto?** → Lo que se nota: peor congelamiento, tiempo de entrada, cuadros por segundo al desplazar y lo que se ve en el vídeo. Bien: sin congelamientos de más de 250 ms y 55 cps o más. Mal: más de 500 ms o menos de 45 cps. Mejorable: lo de en medio.
Por qué: 250 ms es el límite que usa Instruments para llamar «cuelgue» a un bloqueo. Alternativa descartada: una nota única por pantalla, que escondería qué falla.
