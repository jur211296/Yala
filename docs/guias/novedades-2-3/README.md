# Guía de novedades 2.3 (TestFlight 2.3.1 (3))

Artifact para que Jürgen recorra como usuario antiguo o nuevo todo lo que cambió de la 2.2 publicada a la 2.3.1 (3)
de TestFlight, con lo que todavía no llegó, y deje notas «me gusta / mejorar / bug»:
https://claude.ai/artifact/Eb8WZFpfP9XUx9HHjnQJBT (publicada desde la Max el 6-dic, pública con enlace). Las 304
notas de la guía anterior se copiaron a esta por id. Las versiones anteriores quedan en
https://claude.ai/artifact/DCdK3iFdof1A7f4zYmqAcr (2.3 (16), publicada desde la Mini: la cuenta de la Max no puede
escribir en ella, por eso la 2.3.1 estrena URL), https://claude.ai/artifact/9f7BMc2FVzXqysUL4RXkA8 (2.3 (12), de otra
cuenta: por eso la build 13 estrenó URL), https://claude.ai/artifact/NqVZFcKkUpXLP6p44QFtzJ (2.3 (11), de otra
cuenta), https://claude.ai/artifact/G74UBFLDowih9f2Rt5xaoS (hasta la 2.3 (10)) y
https://claude.ai/artifact/3PhSbBHvWRMX3pohZw5Gty (2.3 (7)).

Sus notas se guardan en la base del artifact, colección `notas` (un documento por ítem, con `veredicto`,
`comentario`, `titulo` y `area`). Una sesión las lee con `ArtifactData list` (o `db_list`) sobre esa URL. La página
declara la base con `db` (lectura `view`, escritura `interact`) y `user`; una guía con URL nueva necesita esa
declaración, o las notas se quedan solo en el navegador.

## Qué hay aquí

- `inventario.json`: los 430 ítems (sin capturas). Campos: `id` (`<PR>-<n>`, estable entre versiones: las notas se
  guardan por id), `pr`, `titulo`, `area`, `seccion` (`nuevo` · `existente` · `ambos` · `fuera`), `tipo`, `ruta`,
  `que_cambio`, `por_que`, `estado` (`listo` · `activable` · `todavia_no` · `retirado` · `fuera`), `activar`, `pro`, `como_probar`,
  `orden` (recorrido del usuario nuevo), `build` (`1` a `8` · `web` · `no`), `nuevo_guia` y `cambio_guia` (qué cambió
  desde la versión anterior de la guía).
- `plantilla.html`: la página; `__DATA__` se sustituye por el inventario con capturas. Los dos recorridos guiados
  (`ROUTES.existente` y `ROUTES.nuevo`) van escritos ahí, por id.
- `capturas.json`: las 37 capturas de la guía (un objeto id → data URI JPEG, 1,5 MB), guardadas desde el 6-dic para
  no depender del artifact publicado. Una captura nueva se suma aquí por id.
- `construir.py <salida.html> [capturas.json]`: arma la página con el inventario y las capturas.
- `extraer_capturas.mjs <url> <capturas.json>`: vuelve a sacar las capturas del bloque `<script id="data">` de una
  guía publicada y pública (Chrome sin cuenta; corre en la Max, la Mini no tiene Chrome).
- `actualizar_2026_11_16.py`: el delta del 16-nov aplicado sobre el inventario del 15-nov (ya aplicado; no se repite).
  La próxima actualización: un script igual, que primero ponga `nuevo_guia` a false en todo.
- `armar_datos.py`: las correcciones aplicadas sobre la clasificación de los PR (estados medidos en producción,
  ítems que faltaban, lo que no entra en el build). Lee ficheros intermedios que no se guardan en el repo.

## Cómo se armó (15-nov-2026)

- **Alcance:** PR mergeados en `2.3` entre el tag `v2.2` y el corte del build, el merge del barrido final
  (commit `a64a2bafb`): el archivo de 2.3 (1) se hizo desde el bump de versión, que lo contiene. Se excluyen los
  merges de 2.2 en 2.3 (ya publicados) y los PR solo de tests, docs o proceso.
- **Fuera del build:** los PR mergeados después del corte (nube: cifrado y fotos a la vista, volver a tu iCloud;
  arreglo de Grupos en Yala web) y los PR abiertos de 2.3.
- **Estados medidos en producción el 15-nov:** `/config` del gateway de producción (`appleWebSignInRolloutPercent`
  0, `aiCloudExploreRolloutPercent` 0); rutas `/mail/*` presentes (401 con ruta existente, 404 sin ella); MX de
  `yalainbox.com` en Cloudflare. El gateway de producción corre la base `3b8529af1` (RUNBOOK-staging-ddl):
  incluye recibos de Grupos, `paymentHint` y gastos hormiga con IA, pero no el cupo de 5 recibos al día de Grupos.
- **Sin verificar:** la migración D1 y la regla de Email Routing del correo del banco en producción.

## Actualización del 16-nov-2026 (TestFlight 2.3 (2))

- **Corte de la 2.3 (2):** el merge de Yala web en producción (`b2db13a35`), base del PR del número de build. Subida a
  TestFlight el 16-nov a las 16:30 (Lima). Entran los PR mergeados entre los dos cortes: nube (cifrado y fotos, volver a
  iCloud, cambiar de cuenta), archivar cuentas, Grupos (lote 01), VoiceOver, Tendencias, calendario, categorías,
  nota de salud, hacer recurrente, «Tu saldo hoy», ficha de cuenta, tarjetas personalizables, bugs del barrido y la parte
  de la app de «Tu IA registra en Yala».
- **Todavía no en TestFlight:** importar de Splitwise o Tricount (mergeado a las 16:51, después del corte), y en cola de
  auto-merge voz/foto/Yala IA de Grupos como en personal y los filtros rápidos de Registros.
- **Medido en producción el 16-nov:** `/config` del gateway igual que el 15-nov (`appleWebSignInRolloutPercent` 0);
  conector de IA de producción sin desplegar (Cloudflare 1042 en `yala-mcp-production`); Yala web 200 en
  `app.yala-app.pe`. El cupo de recibos de Grupos se da por activo porque el gateway de producción se desplegó desde 2.3
  ese día (deducido del despliegue, sin probar 6 recibos).

## Actualización del 23-nov-2026 (TestFlight 2.3 (7))

- **Alcance:** los PR mergeados en `2.3` desde el corte de la 2.3 (2) hasta el de la 2.3 (7), que lleva también
  «Hacer recurrente» con pantalla de éxito. 131 PR revisados: 120 ítems nuevos de 78 PR que cambian la app y 52 PR
  descartados (web, pruebas, CI, docs, maquetas o proceso), con su motivo en `delta_2026_11_23.json`; el de Yala IA al
  100 % solo cambia un ítem existente (Navegadores conectados).
- **`build` de cada ítem nuevo:** la primera build de TestFlight que lo llevó (3 a 7), por la hora de merge frente al
  PR del número de cada build.
- **Cambios sobre ítems existentes:** 28, con su `cambio_guia`. Estado nuevo `retirado`: lo que llegó en una build y
  otra posterior reemplazó (las categorías sugeridas bajo el monto, la barra de búsqueda de Registros, la hoja «Ver
  los 7 pasos», entre otros). Importar de Splitwise o Tricount, voz/foto/Yala IA de Grupos y los filtros rápidos de
  Registros pasan a «listo» (entraron en la 2.3 (3)).
- **Medido en producción el 23-nov:** `/config` del gateway con `aiCloudExploreRolloutPercent` 100 y
  `appleWebSignInRolloutPercent` 0; `mcp.yala-app.pe` y `app.yala-app.pe` responden 200.
- **Notas de Jürgen:** la colección `notas` del artifact estaba vacía el 23-nov. Si dejó notas, quedaron solo en el
  navegador de su teléfono.
- **Capturas:** las 16 del iPhone 14 se conservan salvo la de los logos de pagos (mostraba los distintivos viejos), y
  se suman 6 del simulador con el seed `realista`: bienvenida, hoja de Salud financiera, Nuevo registro, Estadísticas,
  Pagos planificados con «Reusar» y Flujo de caja.
- **Script:** `actualizar_2026_11_23.py` aplica el delta (ya aplicado; no se repite).

## Actualización del 24-nov-2026 (TestFlight 2.3 (8))

- **Alcance:** los PR mergeados en `2.3` desde el corte de la 2.3 (7) hasta el de la 2.3 (8), con «Estadísticas ›
  Resumen: opción B» dentro. 18 PR revisados: 14 ítems nuevos (todos llegan en la 2.3 (8)), 10 cambios sobre ítems
  existentes con su `cambio_guia`, y 4 PR descartados con su motivo en `delta_2026_11_24.json`.
- **Conector de Grok:** el arreglo que deja conectar Grok Bot y Grok web es del servidor; no viaja en la build y
  espera su despliegue. Se anota en el ítem de «Ajustes › Tu IA».
- **Medido en producción el 24-nov:** `/config` del gateway igual que el 23-nov (`aiCloudExploreRolloutPercent` 100,
  `appleWebSignInRolloutPercent` 0); `mcp.yala-app.pe` y `app.yala-app.pe` responden 200.
- **Notas de Jürgen:** la colección `notas` estaba vacía el 24-nov en las dos guías (la de la Mini y la de la Max):
  no hay notas que marcar como resueltas.
- **Capturas:** se conservan las 21 anteriores y se suman 4 del simulador con el seed `realista` y la rama de la build:
  Estadísticas › Resumen, «Ver subcategorías» en el Flujo de dinero, Pagos planificados en línea de tiempo y Avisos del
  banco.
- **Recorrido del usuario antiguo:** suma 10 pasos con lo nuevo de la build 8.
- **Script:** `actualizar_2026_11_24.py` aplica el delta (ya aplicado; no se repite).

## Actualización del 25-nov-2026 (TestFlight 2.3 (9))

- **Alcance:** los PR mergeados en `2.3` desde el corte de la 2.3 (8) hasta el de la 2.3 (9). 7 PR revisados: 5 ítems
  nuevos (cuatro de la Bandeja sin duplicados y el paso 3 de Gmail del correo del banco), 6 cambios sobre ítems
  existentes con su `cambio_guia` y 2 PR descartados con su motivo en `delta_2026_11_25.json`.
- **iCloud:** la build 9 escribe `CD_InboxDraft.CD_joinRecordRaw`; Dan lo desplegó en Production en los dos contenedores
  el 25-nov (medido con `cktool` a las 06:24) antes de subirla.
- **Medido en producción el 25-nov:** `/config` del gateway igual que el 24-nov (`aiCloudExploreRolloutPercent` 100,
  `appleWebSignInRolloutPercent` 0); `mcp.yala-app.pe` y `app.yala-app.pe` responden 200.
- **Capturas:** se conservan las anteriores; la build 9 no suma capturas nuevas.
- **Recorrido del usuario antiguo:** suma 5 pasos (los cuatro de la Bandeja y Gmail).
- **Script:** `actualizar_2026_11_25.py` aplica el delta (ya aplicado; no se repite).

## Actualización del 25-nov-2026, tarde (TestFlight 2.3 (10))

- **Alcance:** los PR mergeados en `2.3` desde el corte de la 2.3 (9) hasta el de la 2.3 (10). 9 PR revisados: 5 ítems
  nuevos (bugs de cuenta en la nube, «Esto leí» y el chip de Estadísticas), 1 cambio sobre un ítem existente (Primeros
  pasos en un teléfono que tuvo Yala antes) y 6 PR descartados (número de build, servidor, CI y pruebas) con su motivo en
  `delta_2026_11_25_build10.json`.
- **iCloud:** la build 10 no escribe campos nuevos; el esquema de Producción de los dos contenedores coincide con el del
  repo (medido con `cktool export-schema` el 25-nov).
- **Capturas:** se conservan las anteriores y se suma 1 del simulador: «Esto leí» con la moneda cambiada a dólares.
- **Recorrido del usuario antiguo:** suma 2 pasos («Esto leí» con moneda y la hoja de varios).
- **Script:** `actualizar_2026_11_25_build10.py` aplica el delta (ya aplicado; no se repite).

## Actualización del 26-nov-2026 (TestFlight 2.3 (11))

- **Alcance:** los PR mergeados en `2.3` desde el corte de la 2.3 (10) hasta el de la 2.3 (11), con la oferta Pro y el
  mazo centrado dentro. 8 PR revisados: 16 ítems nuevos de 4 PR (los tres lotes de Primeros pasos del iPhone 14 y la
  oferta del mes gratis con el mazo centrado), 3 cambios sobre ítems existentes («Solo gastos» empieza de cero, el
  final con la oferta dentro y el paso 7) y 4 PR descartados (build 10, bitácora, maquetas y barrido) con su motivo en
  `delta_2026_11_26_build11.json`.
- **iCloud:** la build 11 no escribe campos nuevos; el esquema de Producción de `yala` y `yala_dev` coincide con el del
  repo (`cktool export-schema`, 26-nov).
- **Medido en producción el 26-nov:** `/config` del gateway igual que el 25-nov (`aiCloudExploreRolloutPercent` 100,
  `appleWebSignInRolloutPercent` 0); `mcp.yala-app.pe` y `app.yala-app.pe` responden 200.
- **Capturas:** se conservan las 26 anteriores y se suman 7 del simulador con el código de la build: «Otra moneda», la
  fila de pasos, «¡Listo por ahora!», «… viven en Más» con la barra desplegada, el foco del paso 6, el mazo centrado
  con saludo y la oferta del mes gratis en la tarjeta final.
- **Recorridos:** el del usuario nuevo suma 9 pasos de Primeros pasos; el del antiguo, 2 (widget de pagos y nombre del
  presupuesto).
- **Script:** `actualizar_2026_11_26_build11.py` aplica el delta (ya aplicado; no se repite).

## Actualización del 27-nov-2026 (TestFlight 2.3 (12))

- **Alcance:** los PR mergeados en `2.3` desde el corte de la 2.3 (11) (#1188) hasta el de la 2.3 (12), del #1189 al
  #1212. 24 PR revisados: 29 ítems nuevos de 18 PR (Compartido con Grupos | Personas en tres lotes, dividir una boleta
  sin grupo, el pulido de Grupos y de «Esto leí», «Agregar línea» sin duplicados en Flujo de caja, los vídeos de
  Tutoriales y nueve lotes de rendimiento), 6 cambios sobre ítems existentes (la pestaña «Compartido», «¿Con quién?»
  en la fila de captura, la «División» real en el éxito de Grupos, «Esto leí» en grande, Flujo de caja y widgets más
  rápidos) y 6 PR descartados (maquetas, diagnóstico, medición y mantenimiento) con su motivo en
  `delta_2026_11_27_build12.json`. El barrido de QA de la build 12 (#1213) entró después y suma un ítem más
  (`1213-1`, la nota de salud sin nombres repetidos): 30 ítems nuevos en total. El PR que puso al día las pruebas
  de interfaz (#1214) no cambia la app.
- **Compartido en producción:** según `gateway/RUNBOOK.md` y los PR, la marca de persona (g37_01), el alta de persona
  con su lugar reservado (g38_01) y el Worker de Grupos v4 están solo en staging (no lo medí). La lista y el detalle de
  Personas salen de los grupos y funcionan; «Añadir persona», invitarla y «Escribir un nombre» en «¿Con quién?» fallan
  contra producción hasta el despliegue. Por eso «Añadir persona e invitarla» (`1202-3`) va como `todavia_no` y
  «¿Con quién?» (`1202-2`) lo avisa en `activar`. La página web de la invitación sale con la próxima versión de la web.
- **iCloud:** la build 12 no escribe campos nuevos; Producción de `yala` y `yala_dev` coincide con el repo
  (`cktool export-schema`, 27-nov). La marca de persona vive en el almacén de Grupos, que no usa iCloud.
- **Capturas:** se conservan las 33 anteriores y se suman 4 del simulador con el código de la build (seed `grupos`):
  Compartido con sus chips, Personas, el detalle de una persona y el paso de nombres de «Dividir una boleta».
- **Recorridos:** el del usuario antiguo suma 15 pasos (Compartido y Personas, dividir una boleta, el pulido de Grupos,
  «Esto leí» en grande, el «?» de las tortas, «Agregar línea» y Tutoriales); el del nuevo, 1 (Compartido sin grupos),
  y el paso de las pestañas pasa a decir «Panel · Compartido · Registros».
- **Plantilla:** build 12 en las etiquetas y la cabecera, y una nota sobre Personas en «Antes de empezar».
- **Script:** `actualizar_2026_11_27_build12.py` aplica el delta (ya aplicado; no se repite).

## Actualización del 30-nov-2026 (TestFlight 2.3 (13))

- **Alcance:** los PR mergeados en `2.3` desde el corte de la 2.3 (12) (#1215) hasta el de la 2.3 (13), con los cinco que
  quedaban abiertos (avisos y correo, «≈», pruebas estables, barrido y CI del último día del mes). 28 PR revisados: 30
  ítems nuevos de 20 PR, 4 cambios sobre ítems existentes (Dividir una boleta con «Personalizado» y gratis, Compartido
  gratis, «Añadir persona» pasa a «listo» y el correo del banco gratis) y 8 PR descartados con su motivo en
  `delta_2026_11_30_build13.json`.
- **Medido en producción el 30-nov:** `/config` del gateway con `groupsManifestVersion` 4 (era 3 en la build 12), por eso
  «Añadir persona» pasa a «listo» sin probarse en un teléfono; `aiCloudExploreRolloutPercent` 100 y
  `appleWebSignInRolloutPercent` 0; `mcp.yala-app.pe` y `app.yala-app.pe` responden 200.
- **iCloud:** la build 13 no escribe campos nuevos; Producción de `yala` y `yala_dev` coincide con el repo
  (`cktool export-schema`, 30-nov).
- **Recorrido del usuario antiguo:** suma 6 pasos (cápsula de Compartido, boleta con voz, añadir persona, calendario,
  deshacer «Apuntar» y un gasto con un solo aviso).
- **Script:** `actualizar_2026_11_30_build13.py` aplica el delta (ya aplicado; no se repite).

## Actualización del 1-dic-2026 (TestFlight 2.3 (14))

- **Alcance:** los PR mergeados en `2.3` desde el corte de la 2.3 (13) (#1246) hasta el de la 2.3 (14) (merge de #1250).
  10 PR revisados: 16 ítems nuevos de 6 PR (pulido de texto grande y aviso en otra moneda, eco de Grupos, cursor y logo
  propio, Primeros pasos, Dividir una boleta y activar la parte personal), 1 cambio (el cursor del monto llega a los
  campos que faltaban, `1237-2`) y 4 PR descartados con su motivo en `delta_2026_12_01_build14.json`.
- **Fuera de la build:** #1253 (activar Yala completo con la conversación de la bienvenida) seguía en CI al archivar:
  sus dos ítems van como «Aún no en TestFlight». «La propina a partes iguales» (`1252-3`) va como `todavia_no` hasta
  que se despliegue el servidor de IA.
- **iCloud:** la build 14 no escribe campos nuevos; Producción de `yala` y `yala_dev` tiene todos los campos de
  desarrollo (`cktool export-schema`, 1-dic, medido antes y después de los merges).
- **Recorridos:** el del usuario antiguo suma 5 pasos (boleta dictada con «el negro», boleta sin grupos, volver a la
  cuenta sin Primeros pasos, logo propio y un aviso en otra moneda); el del nuevo, 1 (el recibo de ejemplo).
- **Script:** `actualizar_2026_12_01_build14.py` aplica el delta (ya aplicado; no se repite).

## Actualización del 1-dic-2026, noche (TestFlight 2.3 (15))

- **Alcance:** los PR mergeados en `2.3` desde el corte de la 2.3 (14) hasta el de la 2.3 (15) (merge de #1272).
  Entraron todos los que Jürgen pidió esperar: #1272, #1273 y #1275.
- **Delta:** `delta_2026_12_01_build15.json`, 12 ítems nuevos de 9 PR, 2 cambios (los dos de #1253 pasan de «Aún no en
  TestFlight» a la 15) y 8 PR descartados por no cambiar nada que el usuario vea. Los ítems de idiomas van en el área
  «Ajustes y Pro», porque la plantilla no tiene un área propia de idiomas.
- **iCloud:** la build 15 no escribe campos nuevos; Producción de `yala` y `yala_dev` tiene todos los campos de
  desarrollo (`cktool export-schema`, 1-dic). Ningún PR de la build toca modelos.
- **Script:** `actualizar_2026_12_01_build15.py` aplica el delta (ya aplicado; no se repite).

## Actualización del 2-dic-2026, madrugada (TestFlight 2.3 (16))

- **Alcance:** los PR mergeados en `2.3` desde el corte de la 2.3 (15) hasta el de la 2.3 (16) (merge de #1278, el lote
  de cuatro bugs del barrido). Es la última build antes de producción.
- **Delta:** `delta_2026_12_01_build16.json`, 4 ítems nuevos de #1278 (Temas en «Sistema», propina pedida, Grupos tras
  reabrir y «entre todos» en un gasto de grupo desde un recibo) y 3 PR descartados por no cambiar la app.
- **iCloud:** la build 16 no escribe campos nuevos; Producción de `yala` y `yala.groups` tiene los mismos campos que
  desarrollo (`cktool export-schema`, 1-dic, 23:51). La instantánea de Grupos del repo sigue con los dos campos de
  `SplitMember` que ningún código usa.
- **Script:** `actualizar_2026_12_01_build16.py` aplica el delta (ya aplicado; no se repite).

## Actualización del 4-dic-2026 (TestFlight 2.3.1 (1))

- **Alcance:** los PR mergeados en `2.3.1` desde el corte de la 2.3 (16) hasta el de la 2.3.1 (1), la limpieza técnica
  dos. 38 PR revisados: 21 ítems nuevos de 18 PR que cambian la app y 20 descartados (CI, docs, web, proceso), con su
  motivo en `delta_2026_12_04_2_3_1_build1.json`.
- **`build` "2.3.1-1"**, con su propia etiqueta en la plantilla: «1» ya es la 2.3 (1).
- **La Bandeja con IA va como `activable`**: `BANDEJA_IA = "off"` en producción; se enciende desde el servidor.
- **Script:** `actualizar_2026_12_04_2_3_1_build1.py` aplica el delta (ya aplicado; no se repite).

## Actualización del 6-dic-2026 (TestFlight 2.3.1 (3))

- **Alcance:** los PR mergeados en `2.3.1` desde el corte de la 2.3.1 (1) (merge de #1319) hasta el de la 2.3.1 (2)
  (merge de #1349). La 2.3.1 (3) lleva el mismo código que la (2); suma el despliegue de iCloud, Supabase y el gateway
  que «Dejar para después» con grupo necesitaba. 22 PR revisados: 20 ítems nuevos de 13 PR que cambian la app y 9
  descartados, con su motivo en `delta_2026_12_06_2_3_1_build3.json`.
- **`build` "2.3.1-2"**: la 2.3.1 (2) no tuvo actualización propia de la guía; la etiqueta dice dónde llegó cada cosa.
- **Artifact:** quedó en la 2.3 (16) hasta la republicación del 6-dic (abajo).
- **Script:** `actualizar_2026_12_06_2_3_1_build3.py` aplica el delta (ya aplicado; no se repite).

## Republicación del 6-dic-2026 (2.3.1 (3), desde la Max)

- **Capturas:** las 37 del artifact de la 2.3 (16), sacadas sin cuenta del bloque `<script id="data">` con
  `extraer_capturas.mjs` y guardadas en `capturas.json`. Todas tienen su ítem en el inventario; los 20 ítems nuevos de
  la 2.3.1 van con texto, sin captura.
- **URL nueva:** la cuenta de la Max no es editora del artifact de la Mini (`not a writer` al republicar), así que la
  guía estrena https://claude.ai/artifact/Eb8WZFpfP9XUx9HHjnQJBT, pública con enlace (comprobado sin cuenta).
- **Notas:** las 304 de la guía anterior, copiadas por id con `db_write`; ninguna nueva desde el 30-nov.
