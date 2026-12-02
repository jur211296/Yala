# ¿Frena el scroll el flotante? A (botones bajo el hero) vs B (flotante siempre)

Análisis del 2026-12-02 en el iPhone 14 de pruebas (iOS 27.2.1), con la data pesada (16.004 movimientos).
Solo informe: no cambia nada de la app. La variante B existió solo en una copia fuera del repo, para medir.

## Veredicto

- **La demora que se siente no es el flotante.** Lo que de verdad congela la app pasa igual en A y en B: la primera
  entrada a Estadísticas › Resumen bloquea **4,5 s** seguidos (la nota de salud financiera recorre los 16 k movimientos
  por cada presupuesto), y cada vez que entras a Registros se van **~0,4 s** recalculando «Tu dinero hoy».
- **El flotante sí cuesta algo, pequeño y medible.** Cada vez que aparece o se va al bajar: en el Panel y en
  Presupuestos, ~1 fotograma perdido (17 ms); en Registros, un tirón de **117–133 ms** (3 de 3 pasadas en A, 0 en B),
  porque al cambiar su estado se vuelve a calcular la pantalla entera de Registros.
- **Recomendación: quedarse con A** y arreglar las tres causas de arriba (card de 2.4). B quita esos tirones al bajar,
  pero tapa importes desde que entras, añade un toque para registrar a mano y no toca lo que de verdad frena.

## 1. Qué hay hoy (A) y qué cambiaría en B

| Pantalla | Hoy (A) arriba | Al bajar (A) | B |
|---|---|---|---|
| Panel | Fila «Nuevo registro · Voz · Foto · Yala IA» bajo el hero | Sale el par flotante (Yala IA + «+») al pasar 180 pt; se va al volver por debajo de 150 pt | Sin fila; el par flotante siempre |
| Registros (pestaña) | La misma fila bajo el hero | Par flotante cuando la fila sale de la vista | Sin fila; par flotante siempre |
| Estadísticas › Resumen, Tendencias, Distribución, Registros | La misma fila bajo el hero de cada subpestaña | Igual que Registros; al cambiar de chip el flotante se apaga y lo decide la página nueva | Sin fila; par flotante siempre |
| Presupuestos, Pagos planificados | Píldora «Nuevo …» arriba | Flotante «+» al bajar | Sin píldora; «+» siempre |
| Grupos | Fila de acciones del grupo | Flotante al bajar (solo con grupos activos) | Sin fila; flotante siempre |

Cómo aparece y desaparece (código en `2.3`, sin tocar):

- **Panel** (`Yala/App/Views/Panel/PanelView.swift`): `onScrollGeometryChange` lee el desplazamiento en cada fotograma
  del scroll, pero solo **escribe** `showFloatingActions` al cruzar los umbrales 180/150 (histéresis). El flotante
  entra con un fundido (`.transition(.opacity)` + `.animation(value:)`). El mismo cierre decide también el título de
  la barra, así que en B sigue corriendo igual: lo único que deja de pasar es el cambio de estado al cruzar.
- **Resto de pantallas** (`Yala/App/Views/Shared/TopPrimaryAction.swift`): `onScrollVisibilityChange(threshold: 0.5)`
  colgado del botón de arriba. SwiftUI avisa solo cuando el botón cruza la mitad visible; el primer «no visible» al
  montar se confirma a los 400 ms.
- **¿Re-renderiza?** Sí, poco: cada cruce cambia un `@State` del dueño (PanelView, DetailContainerView,
  RecordsStandaloneView…) y SwiftUI re-evalúa su `body`. Medido en el peor escenario (subir y bajar 16 veces por el
  umbral del Panel en 14 s): **5–12 ms de `body` del dueño en total**. Las pilas con el flotante o la fila suman
  **0–3 ms por ventana** en todas las pasadas.

## 2. Método

- **Build**: copia del repo con `Release-Dev` optimizado y `DEBUG` encendido solo en la copia (para poder sembrar la
  data), igual que el lote de rendimiento del 26-nov (`docs/qa/rendimiento-iphone14-2026-11-26/`). Dos apps: `A`
  (código tal cual) y `B` (`scripts/variante_b.py` aplicado a la copia).
- **Datos**: almacén `YalaModel-UITest` con 16.004 movimientos, 9 cuentas, 24 presupuestos, 34 pagos planificados;
  lanzamiento `-uitest -uitest-skip-onboarding -defaultPeriod last30Days` (el mes en curso estaba vacío).
- **Instruments por `xctrace`** sobre el iPhone 14 (Wi-Fi): Time Profiler + Hitches + Thermal State. Los gestos los
  hace `device-mcp-cli` (flick de 90 ms; arrastre lento sin inercia en el escenario 4). Cada pasada corre los cuatro
  escenarios seguidos y marca inicio y fin de cada ventana en un CSV (`scripts/escenarios.sh`).
- **Orden balanceado**: A1, B1, B2, A2, A3, B3, para que el calor y la hora no caigan siempre del mismo lado.
- **Métricas por ventana** (`scripts/analizar.py`): % del tiempo con el hilo principal ocupado (muestras del Time
  Profiler), tirones por segundo y el peor (Hitches, proceso Yala), pasadas fuera de pantalla (trabajo de render),
  estado térmico, y cuánto pesan las pilas con el flotante o la fila. `scripts/comparar.py` da media ± desviación por
  variante y marca con `*` solo lo que **supera la variación entre pasadas**; lo demás es ruido.

Escenarios:

1. **E1 Bajar rápido**: 6 flicks abajo y 6 arriba en Panel, Registros, Est. Resumen, Tendencias, Distribución,
   Presupuestos y Pagos.
2. **E2 Cambiar y bajar ya**: tocar Panel o Registros y bajar en cuanto suelta el toque (3 rondas); cambiar de chip en
   Estadísticas y bajar (2 rondas).
3. **E3 Entrar, salir y volver**: Más → Pagos y Más → Resumen, 3 veces, bajando cada vez.
4. **E4 Por el umbral**: 8 subidas y bajadas lentas cruzando el punto donde aparece y se va el flotante (Panel y
   Registros).

## 3. A contra B, por escenario

Media de 3 pasadas por variante (E2 y E3 repiten dentro de cada pasada: 9 o 18 ventanas). `*` = la diferencia supera la
variación entre pasadas; sin `*` es ruido. E4 Panel usa 2+2 pasadas: en A1 y B1 el arrastre empezaba sobre la gráfica
de saldo, que se queda el gesto, y no desplazaba.

| Esc. | Pantalla | n | Hilo ocupado A / B | Tirones/s A / B | Peor tirón A / B | Lectura |
|---|---|---|---|---|---|---|
| E1 | Est. Distribución | 3+3 | 50.6 / 49.9 % | 1.12 / 1.24 | 17 / 17 ms | ruido |
| E1 | Est. Resumen | 3+3 | 100.0 / 99.9 % | 0.00 / 0.00 | 0 / 0 ms | ruido |
| E1 | Est. Tendencias | 3+3 | 58.0 / 55.9 % | 1.39 / 0.94 | 17 / 17 ms | ruido |
| E1 | Pagos planificados | 3+3 | 44.2 / 43.3 % | 0.49 / 0.32 | 11 / 11 ms | ruido |
| E1 | Panel | 3+3 | 41.6 / 38.7 * % | 2.21 / 0.79 * | 17 / 17 ms | menos tirones en B |
| E1 | Presupuestos | 3+3 | 56.1 / 50.6 * % | 2.13 / 0.91 * | 17 / 22 ms | menos tirones en B |
| E1 | Registros | 3+3 | 48.8 / 42.1 * % | 2.31 / 1.96 | 122 / 17 ms * | sin el tirón largo en B |
| E2 | Chips de Estadísticas | 18+18 | 63.4 / 63.6 % | 3.62 / 2.61 | 24 / 124 ms | ruido |
| E2 | Panel | 9+9 | 84.5 / 86.8 % | 4.26 / 3.73 | 17 / 17 ms | ruido |
| E2 | Registros | 9+9 | 97.4 / 98.7 % | 1.35 / 0.91 | 154 / 17 ms | ruido |
| E3 | Pagos planificados | 9+9 | 60.3 / 55.8 % | 1.94 / 1.93 | 132 / 104 ms | ruido |
| E3 | Resumen | 9+9 | 62.5 / 64.6 % | 2.20 / 2.57 | 82 / 141 ms | ruido |
| E4 | Panel | 2+2 | 64.3 / 61.2 * % | 3.00 / 1.93 * | 58 / 58 ms | menos tirones en B |
| E4 | Registros | 3+3 | 42.5 / 41.6 % | 0.86 / 0.64 | 44 / 50 ms | ruido |

Lo que dicen los números:

- **E1 y E4 en Panel y Presupuestos: B tiene menos tirones**, siempre de un fotograma (peor tirón 17 ms en las dos). En
  E4 Panel (16 cruces del umbral en 14 s) A pierde ~15 fotogramas más que B: **~1 por cada vez que el flotante entra o
  sale**. En A los tirones salen en pareja, separados ~0,1 s: el del cambio de estado y el del fundido del cristal.
- **E1 Registros: el tirón largo es del flotante.** En las 3 pasadas de A hay un tirón de 117–133 ms al bajar y subir;
  en B, ninguno. Coincide con 26 ms de `RecordsStandaloneView.body` → `computeTransactionDateRange` (recorre los 16 k
  para el rango de fechas del calendario): el estado del flotante vive en la vista de Registros, y cada vez que cambia
  SwiftUI vuelve a pintar la pantalla entera.
- **E2 y E3 (cambiar de pestaña, entrar y volver): ruido.** Ahí el hilo principal está ocupado el 84–99 % del tiempo en
  A y en B por igual: lo que frena al entrar no depende del flotante.
- **B pinta más cristal todo el rato**: 4–8 pasadas fuera de pantalla más por fotograma en Registros, Resumen y Panel.
  No da tirones en el iPhone 14, pero es trabajo de GPU constante mientras el flotante está a la vista.
- **E4 Registros no sirve para Registros**: el arrastre casi no cruzó el punto (5–7 ms de `body`, frente a 26 ms por
  cruce). Lo de Registros lo da E1.
- Estado térmico: Nominal al empezar, Fair desde E2 en todas las pasadas, A y B igual.

## 4. Entonces, ¿qué frena?

Lo que más pesa, medido en estas mismas trazas (pasa igual en A y en B):

| Qué | Cuánto | Dónde |
|---|---|---|
| Primera entrada a Estadísticas › Resumen | Hilo principal bloqueado **4,55 s** seguidos (A1); la ventana E1 de Resumen, 100 % ocupada y **0 fotogramas** en las 6 pasadas. El esqueleto se ve más de 4 s. | `StatisticsRecalculation` → `InsightsViewModel.calculateFinancialScore` → `FinancialScoreCalculator.calculateBudget`: por cada presupuesto y cada tramo, `BudgetsViewModel.filterTransactions` sobre los 16 k (1,0–1,3 s en la ventana de 2 s) y `Budget.spendingAccountIDs` (0,3 s). El Panel ya pasa un índice por fechas (`IndiceFechasMovimientos`, lote 4 de eficiencia); Estadísticas no lo pasa. |
| Cada entrada a Registros | **~0,4 s** (5 de 5 entradas): el 97–99 % del segundo y pico después del toque | `StatsHeroView.recalculateMoney` → `LiveBalanceCalculator.SumaSaldoVivo.sumar` (0,27–0,30 s) + `Account.sumsInBalance` (0,13 s). En Estadísticas la cifra se guarda (`StatsMoneyTodayMemory`); Registros no la recibe y la calcula cada vez. |
| Cada cambio de pestaña | 0,1–0,15 s | `SessionState.installAccountLinesSource`, desde la etiqueta del chip de cuenta de Registros. |
| Cada vez que se repinta Registros (también al entrar o salir el flotante) | ~26 ms por vez | `DetailContainerViewModel.computeTransactionDateRange`, llamado dentro del `body` de `RecordsStandaloneView`. |

El flotante y la fila de botones, en sí, no pesan: sus pilas suman 0–3 ms por ventana en todas las pasadas, y el
`body` del Panel al cruzar el umbral 16 veces, 5–12 ms en total.

## 5. Experiencia

Capturas reales del iPhone 14, A (hoy) y B, en `~/Claude/entregas/2026-12-02-analisis-flotante-vs-botones-hero/evidencia/`.

| | A (hoy) | B (flotante siempre) |
|---|---|---|
| Al entrar (arriba) | Nada tapa. La fila «Nuevo registro · Voz · Foto · Yala IA» dice qué se puede hacer. | El par flotante (2 × 56 pt a la derecha) tapa desde el primer segundo: la gráfica de saldo y su eje («Hoy», 390K) en el Panel, el importe de la 2.ª fila en Pagos, la flecha de «Te falta pagar» y «Resumen con IA» en Resumen. |
| Al bajar | Igual que B: el par aparece y tapa los importes alineados a la derecha (Gastos del Panel, importes de Registros). | Igual. |
| Girado | Al bajar, los dos botones en fila tapan importes. | Desde arriba: tapa el total del día y la primera fila. |
| Última fila | Las dos dejan aire abajo (`fabStackClearance`): la última fila se ve al final del scroll. | Igual. |
| Teclado | No medido: en estas pantallas no hay campo de texto a la vista. | No medido. |
| Registrar a mano | **1 toque** en «Nuevo registro» arriba; al bajar, 2 (el «+» abre un menú). | **2 toques** siempre: «+» → Manual. |
| Cerca del pulgar | La fila queda arriba (y ≈ 240–390 pt), lejos del pulgar; al bajar aparece el «+» a la altura del pulgar (y ≈ 709). | El «+» siempre a la altura del pulgar. |
| Se entiende | La fila nombra cada acción con texto. | Dos círculos con icono; Voz e Imagen solo se descubren al abrir el menú. |

El iPad no se midió en esta sesión (solo había el iPhone 14).

Resumen de experiencia: B gana en cercanía al pulgar y pierde en lo demás (tapa cifras desde que entras, un toque más
para lo más frecuente, acciones escondidas en un menú). A ya combina lo bueno de las dos: acciones a la vista al
entrar y el «+» al pulgar al bajar.

## 6. Recomendación

**A, con tres arreglos de rendimiento que no dependen del flotante.** Razón en una frase: lo que frena es el cálculo
al entrar en Resumen y en Registros, que pasa igual en B, y B cambiaría la experiencia a peor (tapa importes y añade un
toque) para quitar tirones de un fotograma.

Alcance propuesto para una card de 2.4 (sin crear), por orden de lo que se nota:

1. **Resumen no se congela al entrar** — pasar el índice por fechas (`IndiceFechasMovimientos`) a
   `FinancialScoreCalculator.calculate` desde `StatisticsRecalculation`, como ya hace el Panel. Esperado (inferido, no
   medido): casi todo el bloqueo de 4,5 s, porque `filterTransactions` y `spendingAccountIDs` son el 64–68 % de la ventana. Costo: S (medio día con test de paridad de la nota
   entre Panel y Resumen).
2. **Registros entra sin pausa** — que la pestaña Registros reciba la memoria de «Tu dinero hoy» como Estadísticas
   (`StatsMoneyTodayMemory`). Esperado: ~0,4 s menos por entrada. Costo: S.
3. **Registros sin tirón al bajar** — sacar `computeTransactionDateRange()` del `body` de `RecordsStandaloneView`
   (calcularlo una vez por cambio de datos) o mover el estado del flotante a una vista propia. Esperado: desaparece el
   tirón de 117–133 ms cuando el flotante entra o sale. Costo: S.
4. (Opcional) Medir por qué `installAccountLinesSource` corre en cada cambio de pestaña (0,1–0,15 s). Costo: M.

Cómo se comprueba después: repetir E1, E2 y E3 con `scripts/pasada.sh` en el iPhone 14 contra estos números.

Si aun así se prefiere B: el cambio de vistas es S (quitar la fila y la píldora y dejar el flotante en `true` en 7
vistas, como `scripts/variante_b.py`), pero las pruebas lo suben a M–L: 107 ficheros de `YalaUITests` nombran los
botones de la fila (`*_action_new`, `_action_voice`, `_action_image`, `_action_ai`, `_quick_actions`), y habría que
decidir qué hacer con lo que el flotante tapa arriba.

## Cómo repetirlo

```bash
D=docs/analisis/flotante-vs-botones-hero/scripts; S=<scratch>
bash $D/perfil.sh A . $S                                        # app-A.app (copia del árbol, sin parche)
rsync -a --exclude .git ./ $S/fuente-B/ && python3 $D/variante_b.py $S/fuente-B
bash $D/perfil.sh B $S/fuente-B $S                              # app-B.app (el parche vive solo en la copia)
bash $D/pasada.sh A 1 $S                                        # graba en el iPhone 14; orden ABBAAB
python3 $D/analizar.py $S/trazas/A1.trace $S/trazas/A1.csv $S/datos/A1.json
python3 $D/comparar.py $S/datos datos/comparar.json
```

Datos crudos por pasada en `datos/` (`*.json` por ventana, `*.txt` legible, `*.csv` con las marcas de cada gesto).
`datos/tirones-*.json` desglosa cada tirón de E1/E4 con lo que hacía el hilo principal (`scripts/tirones.py`).
Las trazas `.trace` (~60 MB cada una) no van al repo: están en
`~/Claude/entregas/2026-12-02-analisis-flotante-vs-botones-hero/trazas/`.

Informe visual (para leer en el teléfono y dejar la decisión): https://claude.ai/artifact/RKHgv11Wy2xQyTQufGRPSn
