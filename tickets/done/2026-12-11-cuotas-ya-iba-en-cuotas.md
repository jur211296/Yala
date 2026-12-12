---
id: 2026-12-11-cuotas-ya-iba-en-cuotas
status: done
priority: high
area: "cuotas, tarjetas"
created: 2026-12-11
updated: 2026-12-12
source: "encargo 2026-12-12-cuotas-ya-iba-en-cuotas · pregunta C, opción B de Jürgen (11-dic-2026) sobre las maquetas (https://claude.ai/artifact/T5V9xUKzJw3Nmh15J1Ms8e) · punto 1 de tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md · card YAL-396"
---

# Cuotas: pasar a cuotas una compra que ya iba en cuotas en el banco

Card: [YAL-396](https://linear.app/yala-pe/issue/YAL-396/cuotas-pasar-a-cuotas-una-compra-que-ya-iba-en-cuotas-en-el-banco).
Construye el punto 1 de `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md` con la opción B de la pregunta C.

## Qué cambia para quien usa la app

Al pasar a cuotas un gasto cuyo corte ya cerró (lo registrado entero antes de Cuotas 2.4), el formulario pregunta
**«Esta compra es de un corte que ya cerró»** con dos opciones, cada una con su primera cuota:

- **«Ya iba en cuotas en el banco»** (elegida por defecto): la primera cuota es la del corte de la compra, como en el
  banco. Si ya corrieron cuotas, lo dice: «Primera cuota el 5 nov 2026 · ya va por la 2 de 12».
- **«La paso ahora»**: la primera cuota es la del corte siguiente a hoy (lo de antes).

Los meses de gracia siguen sobre la base elegida. Con «Ya iba» y la primera cuota ya pagada, la frase bajo «Primera
cuota» va en pasado: «Entró en tu corte del 20 oct · la primera cuota se pagó el 5 nov.» (sin día de corte: «La
primera cuota se pagó el 5 nov.»). Con solo día de pago, la pregunta dice «Esta compra es de un pago que ya pasó».
Sin ninguna fecha en la tarjeta no se pregunta: no hay banco que copiar.

**«Editar cuotas»** carga lo guardado: la opción y los meses de gracia que dan la misma primera cuota. Antes, una
primera cuota anterior a la de hoy salía con 0 meses de gracia y, al guardar, se movía al corte siguiente a hoy.

El chip de cuotas de Nuevo registro y de la Bandeja no pregunta (Jürgen eligió «solo desde el detalle del gasto»).

## Qué se tocó

- `CompraEnCuotasLogic`: `BaseDeLaPrimeraCuota`, `corteDeLaCompraYaCerro`, `primeraCuota(…base:)`,
  `cuotasQueYaCorrieron`, `baseGuardada` y la frase `.yaCorre`.
- `CompraEnCuotasEditorView`: la sección de la pregunta (filas con check, rasgo «seleccionado» para VoiceOver, texto
  que salta de línea), la base en el cálculo de la primera cuota, la carga de lo guardado y el selector de gracia que
  se amplía si lo guardado pasa de 3 meses.
- `L10n+Cuotas24` y ocho claves nuevas en `Cuotas24.strings` de los 16 idiomas.

## Pruebas

- `YalaTests/Cuotas24/YaIbaEnCuotas/YaIbaEnCuotasTests`: la laptop de S/ 6,399 en 12 cuotas del 25 de septiembre,
  pasada el 11 de diciembre con «Ya iba», da el corte de noviembre del banco al céntimo (S/ 533.25 de cuota + lo
  comprado entero); compras de 1 a 12 meses atrás cuentan sus cuotas corridas y la tarjeta las da por facturadas;
  editar sin tocar no mueve la primera cuota (12 meses × 2 bases × 4 gracias, y una gracia de 40 meses); casos sin
  pregunta (corte abierto, tarjeta sin fechas); textos en 16 idiomas.
- `CorteCuadraConElBancoTests`, `PrimeraCuotaCorteTests` y `CompraEnCuotasLogicTests` siguen verdes.
- `YalaUITests/Cuotas24/YaIbaEnCuotas/CuotasYaIbaEnCuotasUITests`: la pregunta sale con «Ya iba» elegida, «La paso
  ahora» mueve la primera cuota, se guarda «Ya iba» y «Editar cuotas» la recupera con la misma primera cuota. Verde a
  tamaño normal. A AX5 la pregunta se lee entera (captura); la prueba no llega a la frase del pie, que queda fuera de
  pantalla.

## Revisor con checklist

El selector de la checklist no dispara con las rutas de `Cuotas24/`; como el encargo pide la revisión de cálculo
financiero, un revisor con cinco ítems escritos para el cambio. Ronda 1: cinco hallazgos.

- Sin fechas en la tarjeta salía la pregunta para cualquier gasto anterior a hoy: **arreglado** (no se pregunta).
- Con solo día de pago, la frase seguía en presente con una fecha pasada: **arreglado** (frase en pasado sin corte).
- «Editar cuotas» sin pregunta mezclaba el «hoy» fijo del formulario con la hora de guardar (a medianoche del corte
  podía mover la primera cuota un mes): **arreglado** (el mismo «hoy» en los dos).
- Un tope de 36 meses de gracia al cargar podía mover una primera cuota muy lejana: **arreglado** (sin tope).
- El chip de cuotas de Nuevo registro, al editar un gasto ya en cuotas, mide la gracia solo hacia adelante: es previo y
  vive fuera del `toca:`; **card aparte**, YAL-411 (ver «Encontrado»).

## Saltado o asumido sin preguntar

- La pregunta sale también en «Editar cuotas» cuando el corte ya cerró, para poder cambiar de opción.
- Con solo día de pago también se pregunta («Esta compra es de un pago que ya pasó»); sin ninguna fecha, no.
- «Cuotas que ya corrieron» = las de día de pago hoy o antes.
- Se añadió una prueba de interfaz en `YalaUITests/Cuotas24/YaIbaEnCuotas/` (fuera del `toca:`, carpeta nueva).

## Decidido sin consultar

- Forma de la pregunta: sección con dos filas y check, no un selector segmentado (a texto grande no cabría).
- Al editar, si lo guardado se puede leer de las dos formas, gana «La paso ahora»; la primera cuota no se mueve en
  ningún caso.

## Encontrado

- `CompraEnCuotasService.elegidas(de:)` (el chip de cuotas al editar un registro desde Nuevo registro) tiene el mismo
  patrón: mide la gracia solo hacia adelante desde hoy. Si alguien abre el chip de un gasto «Ya iba» y confirma sin
  cambiar nada, la primera cuota se mueve al corte siguiente a hoy. No estaba en el `toca:`. Card
  [YAL-411](https://linear.app/yala-pe/issue/YAL-411).
- A AX5, en el detalle del gasto a media altura, el pie (Recurrente · Duplicar · Eliminar) tapa la fila «Cuotas»: hay
  que estirar la hoja para tocarla. Card [YAL-412](https://linear.app/yala-pe/issue/YAL-412).
- `RecordsLote8UITests#test_more_recordsCardSitsRightUnderPanel` falla en 2.4 desde el rediseño de «Más» del 11-dic
  (Panel y Registros quedaron lado a lado; la prueba espera Registros debajo). Ajena a este cambio; salió en el gate.
  Card [YAL-413](https://linear.app/yala-pe/issue/YAL-413).

## Lección

La «gracia» que se calcula al cargar un editor es una lectura de lo guardado: si solo mira en un sentido, guardar sin
tocar nada reescribe el dato. Toda carga de un editor que deriva un parámetro de un valor guardado necesita su prueba
de ida y vuelta.
