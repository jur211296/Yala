# Subida final de 2.3.1 a TestFlight — inventario

Medido el 6-dic-2026 a las 00:06 (Lima) y rehecho a las 03:35, en la Mini, sobre `origin/2.3.1` en `6894a6946` (merge del barrido tras los tirones). La tabla de PR y las cards siguen la medición de las 00:06, con lo que cambió después en «Lo que cambió».

## Veredicto (6-dic, 04:05 Lima)

**Subida: Yala 2.3.1 (3)**, archivada sobre `origin/2.3.1` en `6894a6946` más la rama del PR #1348 (esquemas de iCloud
re-exportados y `pendingProductionDeploy` vacío; no trae código de la app). Todo el código de 2.3.1 está dentro.

- **Número:** `asc builds next-build-number --version 2.3.1` = 3 (última procesada y subida: 2).
- **iCloud:** `cktool export-schema` de Producción, contenedores `yala` y `yala.dev`: los dos tienen
  `CD_InboxDraft.CD_chosenGroupID` (medido a las 03:35). `PersonalCloudKitSchemaParityTests`: 7 de 7.
- **Supabase producción:** `inbox_drafts.chosen_group_id` existe (`qa/cloud/g40_01-remote.sh production state`).
- **Gateway v13:** lo desplegó Dan a la 01:32 según el encargo; no se midió desde aquí.
- **Preflight** (`scripts/asc-preflight.sh`): OK. App y tres extensiones en 2.3.1 (3) (`plutil`);
  `YalaNotificacionSinDuplicar.appex` en `PlugIns/` y firmada (`codesign --verify --deep --strict`).
- **Sentry:** 4 dSYM subidos y commits asociados a `com.jurgenschmidt.yala@2.3.1+3`.

### Lo que cambió desde la medición de las 00:06

- **#1348** (build 2 y medición de los tirones): sigue abierto, con auto-merge y el CI en curso. Ya no está en borrador:
  la build 2 subió. Su rama va fusionada en la de esta subida, así que la build 3 lleva lo mismo.
- **#1350** (este PR): pasa de checkpoint a la subida.
- Ningún otro PR con base `2.3.1` se abrió ni se mergeó después de #1349.
- **Card de «Dejar para después» con grupo (8ump), en qa para Jürgen:** su despliegue ya está hecho. No bloquea.

## PR con base 2.3.1 (desde el 2-dic)

58 PR: 56 mergeados, todos dentro de `origin/2.3.1` (`git merge-base --is-ancestor` del commit de merge). Uno abierto y uno cerrado sin merge.

| PR | Estado | Dentro | Título |
|---|---|---|---|
| [#1285](https://github.com/jur211296/Yala/pull/1285) | closed | NO | chore: prueba del ruleset de 2.3.1 (no mergear) — prueba del ruleset, cerrado a propósito |
| [#1287](https://github.com/jur211296/Yala/pull/1287) | merged | sí | chore(ci): ramas 2.3.1 y 2.4 con CI en push, ruleset y flujo documentado |
| [#1288](https://github.com/jur211296/Yala/pull/1288) | merged | sí | Primer uso sin tropiezos: primera cuenta desde la hoja, puerta de Grupos sin espera ni aviso falso, idioma y primer grupo (lote L07) |
| [#1289](https://github.com/jur211296/Yala/pull/1289) | merged | sí | feat(fluidez): un solo «+» en Panel, Registros y Estadísticas, y los cuatro frenos del informe (L01) |
| [#1290](https://github.com/jur211296/Yala/pull/1290) | merged | sí | feat(solo-gastos): crear y editar cuenta sin saldos, con «Gastado hasta hoy» (lote A) |
| [#1291](https://github.com/jur211296/Yala/pull/1291) | merged | sí | Estadísticas con «Solo gastos»: sin ingresos y con «Sin gastos aún» en el hero (lotes B y C) |
| [#1292](https://github.com/jur211296/Yala/pull/1292) | merged | sí | feat(solo-gastos): widget Saldo, Yala IA y Exportar fuera de pantalla (lote D) |
| [#1293](https://github.com/jur211296/Yala/pull/1293) | merged | sí | Solo gastos · lote E: gastos sin «-», «Sin pagos pausados», pesos reales y VoiceOver |
| [#1294](https://github.com/jur211296/Yala/pull/1294) | merged | sí | Grupos y Dividir una boleta: «Entre los que participan», céntimo justo, empates estables y «(tú)» al unirte (lote L08) |
| [#1295](https://github.com/jur211296/Yala/pull/1295) | merged | sí | CI: la cuarentena se lee de la rama base y las tres pruebas inestables vivas entran con dueño y ticket |
| [#1296](https://github.com/jur211296/Yala/pull/1296) | merged | sí | CI de 2.3.1: el banco de interfaz de lo tocado deja de rozar su tope y la tanda 2 «cortada» queda explicada |
| [#1297](https://github.com/jur211296/Yala/pull/1297) | merged | sí | Bandeja: capa de IA liviana para Apple Pay, aviso y correo del banco (lote L10) |
| [#1298](https://github.com/jur211296/Yala/pull/1298) | merged | sí | Bandeja: emparejar por importe, asociar un pago ya hecho y sugerir al escribir (lote L09) |
| [#1300](https://github.com/jur211296/Yala/pull/1300) | merged | sí | Legal en nl, pl, ja y zh con la política de 2.3.1, manifiesto al día y Apple Pay sin IA sin el permiso |
| [#1302](https://github.com/jur211296/Yala/pull/1302) | merged | sí | Grupos y Bandeja: guardados que fallan no dejan nada a medias (lote A de hallazgos 2.3.1) |
| [#1303](https://github.com/jur211296/Yala/pull/1303) | merged | sí | CI 2.3.1: el gate compara con la base real, bancos que no mueren en el bash del Mac y lista de herramientas del conector desde el código (lote D) |
| [#1304](https://github.com/jur211296/Yala/pull/1304) | merged | sí | Textos y marcas al día con «Solo gastos» y las tasas aproximadas (lote B de hallazgos 2.3.1) |
| [#1305](https://github.com/jur211296/Yala/pull/1305) | merged | sí | Limpieza técnica de 2.3.1: índice de tickets cuadrado, avisos de Swift 6, ícono común en el widget y vista sin uso (lote C) |
| [#1306](https://github.com/jur211296/Yala/pull/1306) | merged | sí | docs(gateway): producción corre acc384c18; el parche de «cuenta sola» ya está en 2.3 |
| [#1307](https://github.com/jur211296/Yala/pull/1307) | merged | sí | Bandeja: sugerencias de descripción como chips al editar un pendiente, igual que en Nuevo registro |
| [#1308](https://github.com/jur211296/Yala/pull/1308) | merged | sí | Permiso de IA vigente en el atajo y «Ya lo pagué» o «Saltar» retiran solo su pendiente (lote E de hallazgos 2.3.1) |
| [#1309](https://github.com/jur211296/Yala/pull/1309) | merged | sí | Destrabe diario del 3-dic: cinco PR de 2.3.1 al día y el rojo del gateway del PR legal |
| [#1310](https://github.com/jur211296/Yala/pull/1310) | merged | sí | Recarga en caliente adoptada en 2.3.1: ayudante solo en desarrollo, binarios limpios y regla de uso |
| [#1311](https://github.com/jur211296/Yala/pull/1311) | merged | sí | Compartido: tu registro sigue la categoría nueva del grupo si no la tocaste, y respeta la que elegiste |
| [#1312](https://github.com/jur211296/Yala/pull/1312) | merged | sí | Yala IA no guarda a ciegas la deuda de antes si no pudo mirar; pruebas que no ensucian el simulador (lote F de 2.3.1) |
| [#1314](https://github.com/jur211296/Yala/pull/1314) | merged | sí | La rama de trabajo pasa de 2.3 a 2.3.1 (CI, nocturna y docs) |
| [#1315](https://github.com/jur211296/Yala/pull/1315) | merged | sí | Sentry deja de recibir la ciudad; el favorito en el iPhone SE ya funcionaba |
| [#1316](https://github.com/jur211296/Yala/pull/1316) | merged | sí | 1.0 entra en 2.3.1 tras el cierre de 2.3 |
| [#1318](https://github.com/jur211296/Yala/pull/1318) | merged | sí | Pagos planificados: el pendiente atrasado de un pago de varios días se lee de su día, y asociar una fecha atrasada no adelanta la próxima |
| [#1319](https://github.com/jur211296/Yala/pull/1319) | merged | sí | Limpieza técnica 2.3.1, segunda tanda: avisos de Swift 6 y docs de despliegue al día |
| [#1320](https://github.com/jur211296/Yala/pull/1320) | merged | sí | Revisión de escapes de diciembre 2026: 40 de 66 bugs nacieron en la 2.3, cuatro propuestas y método para ramas que cambian |
| [#1321](https://github.com/jur211296/Yala/pull/1321) | merged | sí | Barrido QA de 2.3.1 en el iPhone 14: lo nuevo pasa, dos hallazgos bajos y dos pasos antes del primer TestFlight |
| [#1322](https://github.com/jur211296/Yala/pull/1322) | merged | sí | Propuestas para renovar yala-app.pe: 13 secciones con 38 alternativas en maqueta, para elegir |
| [#1323](https://github.com/jur211296/Yala/pull/1323) | merged | sí | Índices sin choques y siempre al día: tickets, cobertura de QA y memoria se generan en vez de editarse en cada PR |
| [#1326](https://github.com/jur211296/Yala/pull/1326) | merged | sí | Esquemas de iCloud del repo al día con Development y Production: el campo de Compartido ya no frena la primera build de 2.3.1 |
| [#1327](https://github.com/jur211296/Yala/pull/1327) | merged | sí | Web: rediseño completo de yala-app.pe con la Bandeja, Compartido gratis, guías paso a paso y dos idiomas |
| [#1328](https://github.com/jur211296/Yala/pull/1328) | merged | sí | Yala 2.3.1 (1) en TestFlight: versión, notas de prueba y guía de novedades |
| [#1329](https://github.com/jur211296/Yala/pull/1329) | merged | sí | docs: reglas de CI y de ramas al día tras el paso a 2.3.1 |
| [#1330](https://github.com/jur211296/Yala/pull/1330) | merged | sí | fix: Yala IA con «Solo gastos» y «Crear mi primer grupo» sin relanzar |
| [#1331](https://github.com/jur211296/Yala/pull/1331) | merged | sí | Pulido de la web y las capturas, y Novedades 2.3 en cinco tarjetas |
| [#1332](https://github.com/jur211296/Yala/pull/1332) | merged | sí | Pulir 2.3.1: favorito marcado, cierre de sesión con progreso, descartar tras crear cuenta, «Reemplazará» al guardar y el «+» con cero |
| [#1333](https://github.com/jur211296/Yala/pull/1333) | merged | sí | Lote nocturno A de 2.3.1: gemelos de la Bandeja, pago de lunes y jueves, permiso de IA vigente y esqueleto del Panel |
| [#1334](https://github.com/jur211296/Yala/pull/1334) | merged | sí | Tirones de 2.3.1: las páginas ocultas ya no recalculan al navegar, y el diagnóstico de toda la app |
| [#1335](https://github.com/jur211296/Yala/pull/1335) | merged | sí | Lote nocturno C del gateway: el código de Gmail con direcciones de muchas cifras y el reintento ante la base saturada |
| [#1336](https://github.com/jur211296/Yala/pull/1336) | merged | sí | Lote nocturno B de 2.3.1: «Solo gastos» en huérfanos y tres pruebas de interfaz rojas o frágiles |
| [#1337](https://github.com/jur211296/Yala/pull/1337) | merged | sí | Lote nocturno D de 2.3.1: el grupo de «Dejar para después» se guarda, aviso del permiso de IA y tres arreglos de «Solo gastos» |
| [#1338](https://github.com/jur211296/Yala/pull/1338) | merged | sí | Registros: entrar y cambiar de período sin congelarse (tirones de 2.3.1 · 3) |
| [#1339](https://github.com/jur211296/Yala/pull/1339) | merged | sí | Tirones 2.3.1 · 1: las páginas que no ves ya no recalculan al navegar |
| [#1340](https://github.com/jur211296/Yala/pull/1340) | merged | sí | Tirones 2.3.1 · 2: el ciclo de la nube confirma por tandas y suelta la pantalla |
| [#1341](https://github.com/jur211296/Yala/pull/1341) | merged | sí | Tirones 2.3.1 · 4: desplazar sin vidrio en el contenido (−86 % de trabajo por cuadro) |
| [#1342](https://github.com/jur211296/Yala/pull/1342) | merged | sí | Tirones 2.3.1 · 6: entrar a Registros carga por tramos |
| [#1343](https://github.com/jur211296/Yala/pull/1343) | merged | sí | Guías de la web en video: Apple Pay, aviso del banco, correo del banco y Conecta tu IA |
| [#1344](https://github.com/jur211296/Yala/pull/1344) | merged | sí | Web con el vocabulario de la app: SEO, datos estructurados, llms.txt, política y términos |
| [#1345](https://github.com/jur211296/Yala/pull/1345) | merged | sí | Tirones 2.3.1 · 5: arranque, Pagos planificados y el esqueleto de 20 s |
| [#1346](https://github.com/jur211296/Yala/pull/1346) | merged | sí | Lote de pruebas y pulido 5-dic: «Ya lo pagué», Vaciar datos y cinco pruebas que mentían o tardaban |
| [#1347](https://github.com/jur211296/Yala/pull/1347) | merged | sí | perf: tirones 2.3.1 · 7 — Flujo de caja, Bandeja, volver a Registros y el ciclo de la nube |
| [#1348](https://github.com/jur211296/Yala/pull/1348) | open | en la build | TestFlight 2.3.1 (2) y el después de los tirones medido — auto-merge con el CI en curso; su rama va dentro de la build 3 |
| [#1349](https://github.com/jur211296/Yala/pull/1349) | merged | sí | docs(qa): barrido de QA de 2.3.1 tras los tirones |

## Cards de la versión 2.3.1 en el tablero

120 cards: 97 done, 19 en backlog, 3 en curso y 1 en qa.

- **Done (97):** 85 enlazan PR; todos sus PR mergeados están dentro. Fuera de la rama solo quedan dos PR que no son de 2.3.1: #1286 (prueba del ruleset de 2.4, cerrado a propósito) y #1317 (1.0 entra en 2.4). #1112 (base 2.3), #1283 y #1313 (base 1.0) están dentro por el merge de 1.0 en 2.3.1 (#1316). Las 12 sin enlace se cruzaron por título y commit: todas dentro (#1289, #1304, #1332, #1336, #1338/#1342, #1339/#1347, #1345, `7dc2f521e`, `00abc024e`).
- **En qa (1):** «Bandeja: “Dejar para después” con un grupo elegido no guarda el grupo» (8ump). El código está dentro (#1302, #1337) y el despliegue también (iCloud y Supabase medidos; gateway v13 según Dan). Espera la prueba de Jürgen; no bloquea.
- **En curso (3):** esta subida; «Verificar en TestFlight los tirones» (build 2 subida y medida; su PR #1348 en auto-merge); «Investigar: tras cerrar la app a la fuerza volvió con la sesión cerrada» (investigación, sin código pendiente).
- **Backlog (19):** seguimiento de CI y pruebas inestables, el hallazgo H1 del barrido («Crear mi primer grupo» girando sin salida) y otros pendientes de 2.4. Ninguno tiene un PR abierto ni código esperando entrar.

## Encargos lanzados de 2.3.1

Hay 24 encargos de 2.3.1 en `encargos/lanzados/` (este incluido). Los que citan PR en el texto (#1321 y #1334) están dentro, y como todo PR con base 2.3.1 salvo #1348 está mergeado y dentro, ningún cierre dejó un PR fuera. El único sin merge es el de la build 2 (#1348), que espera el campo de iCloud.

## Para seguir

1. Jürgen prueba en su iPhone «Dejar para después» con un grupo (notas «Qué probar» de la build 3).
2. #1348 y este PR entran solos con el CI en verde.
