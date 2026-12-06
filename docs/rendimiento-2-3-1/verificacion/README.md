# Verificar los tirones de 2.3.1 en TestFlight, con la cuenta real (5 y 6-dic-2026)

Pedido de Jürgen (5-dic, 07:48 Lima): medir toda la app en el iPhone 14 con la build de TestFlight y la cuenta real en la
nube, antes y después de los arreglos de los tirones, para saber si de verdad mejoró.

## Veredicto

**Mejoró de verdad donde más dolía, y no empeoró nada.** Medido con la misma ruta en TestFlight 2.3.1 (1) (5-dic,
21:38 Lima) y 2.3.1 (2) (6-dic, 02:01 y 02:31 Lima, dos pasadas), la misma cuenta y el mismo iPhone 14.

- **Flujo de caja**: el congelamiento al entrar baja de 2,3-2,5 s a 0,65 s (las dos pasadas: 654 y 659 ms).
- **Presupuestos**: de 1,7 s a 0,3 s (327 y 292 ms).
- **Registros**: entrar, de ~0,7 s a 0,3-0,5 s; «Todo el tiempo» pasa de 5 congelamientos (peor 0,7-0,9 s) a 0-1 de
  ~0,1 s; «Este mes», sin ninguno de más de 100 ms.
- **Compartido** responde en ~0,44 s (antes 1,46 s); **Pagos planificados**, peor congelamiento de 0,76 s a 0,31-0,37 s.
- **Calor y reposo**: tras ~28 min de ruta el teléfono sigue en «Nominal» y Yala gasta 1,2-1,3 % de CPU en reposo
  desde el primer minuto (antes «Fair» y 5,8 % el primer minuto). Ojo: el «antes» venía de tres pasadas seguidas en una
  hora, así que la comparación del calor es orientativa.

**Lo que no cambió** (y va a encargos, abajo):

- **Estadísticas, Resumen**: sigue congelando ~1,2 s al entrar (1.188 y 1.242 ms; antes 0,7-1,6 s). **Distribución**
  ~0,8 s (796 y 811 ms; antes 0,25-0,93 s: la cifra de 252 ms de la pasada buena del «antes» era la excepción).
- **Desplazar el Panel** a 39-43 cps (antes 34-39), con un congelamiento en plena lista porque el Panel recalcula
  mientras se desplaza. Compartido y Comparativa siguen en 37-38 cps.
- **Volver del segundo plano**: 4-7 congelamientos en 3 s (peor 0,55-0,64 s), como antes (2-7, peor 0,68-1,55 s).
- **Cambiar Panel ↔ Registros**: cada cambio congela 0,12-0,21 s (antes ~0,23 s): mejor, pero se nota.
- **Despertares en reposo**: ~124 por segundo, igual que antes.

## Antes y después, pantalla por pantalla

| Pantalla y gesto | Antes (2.3.1 build 1) | Después (build 2, pasada 1) | Después (build 2, pasada 2) |
|---|---|---|---|
| Panel, desplazar | 39 cps (mín. 19) · 3 cong. > 100 ms · peor 319 ms | 39.5 cps (mín. 17) · 3 cong. > 100 ms · peor 337 ms | 43 cps (mín. 17) · 4 cong. > 100 ms · peor 276 ms |
| Registros, entrar | entra 1070 ms · 2 cong. > 100 ms · peor 696 ms | entra 649 ms · 2 cong. > 100 ms · peor 304 ms | entra 1118 ms · 2 cong. > 100 ms · peor 497 ms |
| Registros, «Todo el tiempo» | entra 3088 ms · 5 cong. > 100 ms · peor 721 ms | entra 2372 ms · 1 cong. > 100 ms · peor 114 ms | entra 2363 ms · 0 cong. > 100 ms · peor 95 ms |
| Registros, «Este mes» | entra 2078 ms · 1 cong. > 100 ms · peor 130 ms | entra 1972 ms · 0 cong. > 100 ms · peor 69 ms | entra 1982 ms · 0 cong. > 100 ms · peor 66 ms |
| Registros, desplazar | 58 cps (mín. 26) · 0 cong. > 100 ms · peor 44 ms | 58 cps (mín. 27) · 0 cong. > 100 ms | 57 cps (mín. 30) · 0 cong. > 100 ms |
| Estadísticas, Resumen | entra 2974 ms · 2 cong. > 100 ms · peor 1155 ms | entra 3049 ms · 2 cong. > 100 ms · peor 1188 ms | entra 3122 ms · 2 cong. > 100 ms · peor 1242 ms |
| Estadísticas, Resumen, desplazar | 58 cps (mín. 21) · 0 cong. > 100 ms · peor 35 ms | 53 cps (mín. 26) · 0 cong. > 100 ms · peor 55 ms | 58.5 cps (mín. 16) · 0 cong. > 100 ms |
| Estadísticas, Tendencias | entra 619 ms · 1 cong. > 100 ms · peor 413 ms | entra 614 ms · 1 cong. > 100 ms · peor 413 ms | entra 594 ms · 2 cong. > 100 ms · peor 409 ms |
| Estadísticas, Distribución | entra 536 ms · 1 cong. > 100 ms · peor 252 ms | entra 1135 ms · 1 cong. > 100 ms · peor 796 ms | entra 996 ms · 1 cong. > 100 ms · peor 811 ms |
| Flujo de caja, entrar | entra 3201 ms · 4 cong. > 100 ms · peor 2307 ms | entra 2707 ms · 2 cong. > 100 ms · peor 654 ms | entra 2661 ms · 2 cong. > 100 ms · peor 659 ms |
| Flujo de caja, desplazar | 58 cps (mín. 56) · 0 cong. > 100 ms | 58 cps (mín. 57) · 0 cong. > 100 ms · peor 42 ms | 58.5 cps (mín. 57) · 0 cong. > 100 ms · peor 44 ms |
| Comparativa, entrar | entra 345 ms · 1 cong. > 100 ms · peor 260 ms | entra 356 ms · 1 cong. > 100 ms · peor 265 ms | entra 333 ms · 1 cong. > 100 ms · peor 258 ms |
| Comparativa, desplazar | 32.5 cps (mín. 17) · 0 cong. > 100 ms | 37 cps (mín. 15) · 0 cong. > 100 ms | 38 cps (mín. 15) · 0 cong. > 100 ms · peor 53 ms |
| Presupuestos, entrar | entra 3325 ms · 3 cong. > 100 ms · peor 1746 ms | entra 1830 ms · 1 cong. > 100 ms · peor 327 ms | entra 1809 ms · 1 cong. > 100 ms · peor 292 ms |
| Pagos planificados, entrar | entra 943 ms · 1 cong. > 100 ms · peor 761 ms | entra 642 ms · 2 cong. > 100 ms · peor 374 ms | entra 675 ms · 2 cong. > 100 ms · peor 307 ms |
| Pagos planificados, desplazar | 58 cps (mín. 58) · 0 cong. > 100 ms · peor 35 ms | 59 cps (mín. 56) · 0 cong. > 100 ms · peor 36 ms | 58 cps (mín. 57) · 0 cong. > 100 ms · peor 36 ms |
| Compartido, entrar | entra 1460 ms · 1 cong. > 100 ms · peor 401 ms | entra 436 ms · 1 cong. > 100 ms · peor 401 ms | entra 438 ms · 1 cong. > 100 ms · peor 396 ms |
| Compartido, desplazar | 39.5 cps (mín. 16) · 0 cong. > 100 ms · peor 48 ms | 37 cps (mín. 15) · 0 cong. > 100 ms · peor 47 ms | 37.5 cps (mín. 16) · 0 cong. > 100 ms · peor 52 ms |
| Bandeja, abrir | entra 521 ms · 1 cong. > 100 ms · peor 429 ms | entra 506 ms · 1 cong. > 100 ms · peor 432 ms | entra 545 ms · 1 cong. > 100 ms · peor 467 ms |
| Bandeja, desplazar | 53.5 cps (mín. 23) · 0 cong. > 100 ms | 53 cps (mín. 36) · 0 cong. > 100 ms | 52 cps (mín. 37) · 0 cong. > 100 ms |
| Ajustes, abrir | entra 473 ms · 1 cong. > 100 ms · peor 386 ms | entra 473 ms · 1 cong. > 100 ms · peor 387 ms | entra 518 ms · 1 cong. > 100 ms · peor 423 ms |
| Ajustes, desplazar | 57.5 cps (mín. 52) · 0 cong. > 100 ms | 58.5 cps (mín. 55) · 0 cong. > 100 ms | 58 cps (mín. 54) · 0 cong. > 100 ms |
| Volver del segundo plano | entra 3088 ms · 2 cong. > 100 ms · peor 679 ms | entra 3097 ms · 7 cong. > 100 ms · peor 554 ms | entra 3034 ms · 4 cong. > 100 ms · peor 638 ms |
| Cambiar Panel ↔ Registros | 6 cambios · 6 cong. > 100 ms · peor 255 ms · entrada máx. 1728 ms | 6 cambios · 6 cong. > 100 ms · peor 196 ms · entrada máx. 1746 ms | 6 cambios · 6 cong. > 100 ms · peor 208 ms · entrada máx. 1658 ms |
| Reposo 5 min en el Panel | min 1: CPU 5.8 %, Fair · min 2: CPU 1.5 %, Fair · min 3: CPU 2.3 %, Fair/Nominal · min 5: CPU 1.3 %, Nominal | min 1: CPU 1.3 %, Nominal · min 2: CPU 1.2 %, Nominal · min 3: CPU 1.2 %, Nominal · min 4: CPU 1.3 %, Nominal · min 5: CPU 1.2 %, Nominal | — |

Definiciones en «Cómo se midió». «entra» = del toque al final del último congelamiento de más de 50 ms en los 3 s
siguientes: una pantalla con «entra 1.800 ms» y un solo congelamiento de 0,3 s pinta enseguida y termina de asentarse
después. La pasada 2 no repite el reposo.

## Qué queda y por qué (pilas simbolizadas con el dSYM de 2.3.1 (2))

- **La proyección de lo no planificado** (`ProjectedFlowBuilder.planRemaining`, ~150 ms cada vez en el hilo principal)
  aparece en el Panel al desplazar y al volver del segundo plano, en Estadísticas y en Flujo de caja →
  [`encargos/06-proyeccion-de-lo-no-planificado.md`](encargos/06-proyeccion-de-lo-no-planificado.md).
- **Estadísticas al entrar**: `DetailContainerView.performCalculation` → `StatisticsRecalculation.runInSteps` en un tramo
  largo, y el `fetch` completo de `DetailContainerViewModel.loadData` →
  [`encargos/07-estadisticas-al-entrar.md`](encargos/07-estadisticas-al-entrar.md).
- **Volver del segundo plano y las pestañas**: Spotlight lee sus tandas en el hilo principal, el héroe del Panel calcula
  dentro del `body` y el swizzle de eventos de Sentry pesa en cada toque →
  [`encargos/08-volver-del-segundo-plano-y-pestanas.md`](encargos/08-volver-del-segundo-plano-y-pestanas.md).

## Lote 8 (tirones 2.3.1 · 8, 6-dic-2026): antes y después

Medido en el iPhone 14 (iOS 27.2.1, por cable), Yala Dev optimizado (Release-Dev con `DEBUG` para la semilla) con 3.100
registros sembrados (`-uitest -uitest-seed-volumen`) y la barra de Jürgen (Panel · Compartido · Registros · Más · Buscar).
«Antes» = la base `origin/2.3.1` (`9b460469c`); «después» = la rama del lote. La misma ruta (`scripts/ruta.py` con
`YALA_BUNDLE=com.jurgenschmidt.yala.dev`) y los mismos scripts, en frío y con una traza de calentamiento. Una pasada de cada
uno (la primera del «antes» se descartó: el Instruments del teléfono se trabó a mitad y las trazas siguientes salieron sin
datos; se destrabó matando su `DTServiceHub` y se repitió). Los JSON por tramo están en `lote8/`; las trazas, fuera del
repo. No es la build de TestFlight: las cifras se comparan entre sí, no con la tabla de arriba.

| Gesto | Antes (peor congelamiento) | Después |
|---|---|---|
| Cambiar Panel ↔ Registros (seis cambios) | 377-511 ms | 227-352 ms |
| Volver a Más desde Reportes (dos veces) | 218 y 362 ms | 129 y 148 ms |
| Flujo de caja, entrar | 585 ms | 381 ms |
| Planificación (Presupuestos), entrar | 504 ms | 356 ms |
| Estadísticas, Resumen, entrar | 1.772 ms | 1.122 ms |
| Comparativa, entrar | 614 ms | 477 ms |
| Volver al Panel | 525 ms | 397 ms |
| Volver del segundo plano (peor de la vuelta) | 280 ms | 218 ms |
| Pagos planificados, entrar | 213 ms | 181 ms |
| **Más, primera entrada** | 430 ms | 425 ms |
| Estadísticas, Tendencias / Distribución | 401 / 701 ms | 403 / 699 ms |

Qué lo explica (pilas de TestFlight 2.3.1 (2) y sonda `_printChanges` en el simulador):

- **Cambiar de pestaña** repintaba el Panel y Estadísticas enteros aunque estuvieran ocultos: los dos leían la pestaña
  elegida en su `body`, y el Panel además declaraba «página a la vista» y la fase de la escena. Ahora solo se evalúan la
  página que se va y la que llega (`AlCambiarLaPestanaPrincipal`, `PanelSegunLaPaginaVisible`).
- **Flujo de caja**: «Al 30 tendrías» rehacía la proyección entera y los saldos por mes recorrían cada registro una vez
  por mes; ahora reusa lo convertido y suma en una pasada por tramos.
- **Proyección de lo no planificado**: con plan, el precálculo por tramos también convierte (Panel, Estadísticas, «Al 30»).
- **Estadísticas**: una sola lectura, por tramos; la proyección, en su propio tramo.
- **Presupuestos**: la primera carga, un cuadro después de pintar.

Lo que no cambió y por qué:

- **Más, primera entrada**: 219 de 305 muestras del congelamiento no tienen código de Yala (sistema creando la pestaña por
  primera vez; la pantalla es una lista de tarjetas sólidas). Las vueltas siguientes a Más sí bajaron.
- **Tendencias y Distribución**: cambiar de chip dentro de Estadísticas no entró en este lote.
- **Segundo plano**: el primer congelamiento al volver sigue (~545 ms): Spotlight y el héroe del Panel, pendientes.

## Detalle del «antes» (2.3.1 build 1)

Lo que más pesa en la build 1, de peor a menos malo:

- **Entrar en Flujo de caja**: un congelamiento de 2,3 s (2,3-2,5 s en las tres pasadas) y la pantalla no responde hasta
  los 3,2 s.
- **Entrar en Presupuestos**: 1,7 s de congelamiento; responde a los 3,3 s.
- **Estadísticas, Resumen**: 0,7-1,6 s de congelamiento según la pasada; responde a los ~3 s.
- **Registros**: entrar congela ~0,7 s; «Todo el tiempo» encadena 5 congelamientos (peor 0,7-0,9 s) durante 3 s.
- **Volver del segundo plano**: 2 congelamientos (peor 0,7 s) en los 3 s siguientes. Cada cambio Panel ↔ Registros
  congela ~0,23 s.
- **Desplazar** va a 58 cps donde no hay vidrio en el contenido (Registros, Estadísticas, Flujo de caja, Pagos,
  Ajustes) y a 32-40 cps en el Panel, Compartido y Comparativa.
- **Calor**: tras ~18 min de ruta, el estado térmico queda en «Fair» (un escalón sobre normal) y vuelve a «Nominal» al
  tercer minuto de reposo. Con el teléfono en carga, que también calienta. En reposo Yala gasta 5,8 % de CPU el primer
  minuto y ~1,5 % después, con ~120 despertares por segundo. (El minuto 4 se perdió: la traza se colgó al guardar.)

**Variación entre pasadas** (mismo guion, 20:44, 21:15 y 21:38): desplazar el Panel 34,5 / 38 / 39 cps; peor
congelamiento al entrar en Registros 682 / 631 / 696 ms; «Todo el tiempo» 782 / 895 / 721 ms; Estadísticas, Resumen
1.643 / 678 / 1.155 ms; Flujo de caja 2.297 / 2.514 / 2.307 ms. En el resto la variación ronda el 10-15 %; en
Estadísticas, Resumen, pasa del doble, así que ahí solo cuenta un cambio grande.



## Cómo se midió

- **iPhone 14** (iOS 27.2.1, por cable y en carga), **TestFlight 2.3.1 (1)** con la cuenta real (3.078 registros en el
  diagnóstico de la mañana). Solo se miró: ningún dato creado, editado ni borrado. Los avisos de arranque se cerraron
  con «Más tarde» y la ayuda de Estadísticas con «Cerrar» (estado de la interfaz, no datos); el período de Registros
  quedó en «Este mes», como estaba.
- **Instruments en «todos los procesos»**, que sí funciona contra una build de TestFlight: Animation Hitches por tramo
  (cuadros por segundo, congelamientos del hilo principal) y Activity Monitor + Thermal State en el reposo (CPU,
  despertares y estado térmico).
- **Ruta fija por coordenadas, con marcas de hora** (`scripts/ruta.py`): sin buscar por texto, que pide el árbol de
  accesibilidad y mete trabajo en el hilo principal de la app. Trece tramos de menos de 30 s, en orden, desde Yala
  recién abierta en frío, y después 5 min en el Panel sin tocar.
- **Definiciones** (`scripts/analizar.py`): congelamiento = el hilo principal de Yala no atiende más de 100 ms (hang
  potencial de Instruments, uniendo los contiguos); también se cuentan los de más de 50 ms para comparar con el
  diagnóstico. Entrada = del toque al final del último congelamiento de más de 50 ms que empieza en los 3 s siguientes y antes del toque
  siguiente (0 = ninguno).
  cps = cuadros mostrados por segundo en la pantalla, mediana y mínimo de los segundos enteros del tramo (el iPhone 14
  es de 60 Hz). Estado térmico: el del sistema, con el teléfono en carga.
- **Tres pasadas «antes»; vale la tercera** (21:38). En las dos primeras, el último desplazamiento hacia arriba de la
  Bandeja y de Ajustes llegó al tope de la hoja, la arrastró y la cerró; el toque de «Cerrar» cayó entonces en el botón
  del Panel y la volvió a abrir (visto en el vídeo). La Bandeja quedó en modo «Seleccionar» con 0 elegidos y después
  se cerró: ningún dato tocado. En las hojas la ruta ahora solo desliza hacia abajo y cierra con su botón, y espera
  1,5 s tras cada desplazamiento antes de tocar (un toque con la lista aún en movimiento solo la frena). Los diez
  primeros tramos de las pasadas 1 y 2 sirven como muestra de la variación entre pasadas.
- **Reposo en trozos de 60 s**: una sola traza de 5 min con Activity Monitor se colgó al guardar y no se pudo leer.
- **Grabación de pantalla** de toda la pasada (Device MCP), como evidencia. Los vídeos y las trazas (~470 MB por tramo)
  no van al repo; las rutas, en el cierre del PR.

### Por qué tramos cortos

Con «todos los procesos», una traza de 70 s con tres instrumentos guardó solo los primeros ~28 s, y una de 120 s se colgó
al guardar y dejó Instruments trabado en el teléfono (las trazas siguientes salían vacías). Lo destrabó matar el
`DTServiceHub` del iPhone con `devicectl device process signal`. Con Animation Hitches solo y menos de 30 s, cada traza
sale entera.

### El «después» (6-dic-2026)

- **2.3.1 (2)** subida esa noche desde la Max (archivo, preflight en OK, extensiones firmadas, grupo interno automático)
  e instalada en el iPhone 14 **como actualización desde TestFlight**: sin borrar ni reinstalar, con los datos dentro.
  Antes de medir: «Continuar» en las dos pantallas de TestFlight, «Más tarde» en el aviso de suscripciones (estado de la
  interfaz) y ~2 min de sincronización. Ningún dato creado, editado ni borrado; no se creó nada `PRUEBA-VERIFICACION`.
- Las coordenadas de `scripts/ruta.py` se comprobaron pantalla por pantalla en la build 2 (Registros y su menú de
  período, Más, Estadísticas, Reportes): no cambió ninguna.
- Una traza de calentamiento de 5 s antes de la pasada (la primera tras instalar se corta). Pasada 1 con el reposo, a
  las 02:01; pasada 2 solo con la ruta, a las 02:31. Las dos desde Yala cerrada y abierta en frío, ~15 s después.
- Entre las dos pasadas el Panel pasó de S/ -8.146,45 a S/ -7.584,19 y la salud de 87 a 86 sin tocar nada: lo trajo la
  sincronización o el cambio de hora (02:30), no la ruta, que solo mira.
- Pilas: `xctrace symbolicate` no aceptó el dSYM; se exportó la tabla `time-profile`, se filtró el hilo principal de
  Yala dentro de cada congelamiento y se simbolizó con `atos -l <load-addr>` (UUID del binario = el del dSYM).
- Los JSON de cada tramo están en `despues/` (pasada 1) y `despues-2/` (pasada 2); las trazas y los vídeos, fuera del
  repo (rutas en el PR).
