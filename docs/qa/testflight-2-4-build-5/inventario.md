# TestFlight 2.4 build 5 · inventario

Medido el 17-dic-2026 desde las 05:15 (Lima), en la Max. Archivado sobre `c13627fa3` (`origin/2.4`) más el commit de
versión de esta rama. Todo en solo lectura: esta sesión no desplegó nada.

## Veredicto

**Se subió Yala 2.4 (5).**

- **Archivado y verificación previa:** `asc xcode archive` (Release, firma automática con `-allowProvisioningUpdates`) y
  `bash scripts/asc-preflight.sh` → OK. La app y las cuatro extensiones dicen 2.4 (5) en `plutil`, van en `PlugIns/` y
  firmadas (`codesign --verify --deep --strict`). `SENTRY_DSN` de la app, con valor válido.
- **Sentry:** el post-action subió los 5 dSYM y asoció los commits a `com.jurgenschmidt.yala@2.4+5`.
- **App Store Connect:** `asc xcode export --wait`; procesada `VALID`, sin cifrado que declarar, en prueba interna
  (`IN_BETA_TESTING`). El grupo «Test interno» (2 testers) recibe todas las builds solo. «Qué probar» cargado en es-MX desde
  `notas-que-probar.txt` (2775 caracteres).
- **Aviso del exportado, no frena:** el de siempre, los símbolos de `Sentry.framework`. Ninguno nuevo.
- **Número:** `asc builds next-build-number` → 5. `CURRENT_PROJECT_VERSION` 5 y `MARKETING_VERSION` 2.4 en los 28 bloques.

## Base

- `origin/2.4` = `c13627fa3`, el merge del PR del barrido (#1542). Su informe dice «La subida puede seguir: sí».
- **Los 57 PR con base 2.4 del #1486 al #1542 están mergeados y dentro de la base.** 36 son nuevos frente a la build 4
  (`f8dc22dfd`). Al empezar no quedaba ninguno abierto.
- El código de la app es el que midió el barrido (`b94cd5335`): después solo entró su informe.

## Lo que no viene

- **Invitar a un grupo por correo (opción B).** El encargo lo daba por hecho con #1511, pero ese PR solo trae la búsqueda.
  Jürgen eligió la B el 16-dic y falta construirla: servidor, 16 idiomas y despliegue de Dan.
  [YAL-40](https://linear.app/yala-pe/issue/YAL-40).
- **Pulido chico de 2.4** ([YAL-521](https://linear.app/yala-pe/issue/YAL-521)). Su sesión se cortó el 16-dic a medias, sin
  commits ni PR; sus cambios siguen sin guardar en su worktree de la Max. No está terminado: build 6.

## Despliegues, medidos en solo lectura

| Pieza | Cómo | Resultado |
|---|---|---|
| iCloud, Producción | `xcrun cktool export-schema --environment production`, contenedores `yala` y `yala.dev` | Idénticos a `Cloudkit Schemas/yala-production.ckdb` y `yala_dev-production.ckdb`. `pendingProductionDeploy` vacío |
| Pruebas de esquema | `PersonalCloudKitSchemaParityTests` y `CloudSyncSchemaParityTests` | En verde: 46 pruebas en 2 suites |
| `@Model` cambiados | `git diff f8dc22dfd c13627fa3` | Ninguno |
| Supabase, lo que usa la app | `git diff f8dc22dfd c13627fa3 -- '*.sql' qa/cloud gateway/migrations` | Sin migraciones |
| Supabase, lo que usa la web | El mismo diff, en `webapp/supabase/` | **Dos ficheros nuevos, de Dan**: `web4_01_metas_lectura.sql` y `web5_01_bandeja_columnas.sql` |
| Worker del gateway | `GET /config` de producción y staging | `manifestVersion` 18 y `groupsManifestVersion` 5, igual que los dos manifiestos |
| Código del gateway | `gateway/src/mail/read.ts` (#1498) | Cambió y **su despliegue es de Dan**. La app quita el prefijo por su cuenta |

**Por qué las dos de la web no frenan la app:** solo dan lectura al rol `yala_mcp_reader`, que usan la web y el conector.
Ningún fichero de la app lo nombra, y la web funciona sin ellas (Metas dice que aún no está; la Bandeja sale como antes). El
informe del barrido decía «nada nuevo en Supabase»: le faltaron estas dos. **No se midió si ya están aplicadas**: esta sesión no
tiene acceso a la base; los tickets de la web las dan por pendientes. Comando, primero en staging y luego en producción:
`psql -v ON_ERROR_STOP=1 -f webapp/supabase/<fichero>.sql "$SUPABASE_DB_URL"`. Cada fichero trae su transacción.

## La configuración de Sentry de la Max

`~/Yala/Secrets.xcconfig` de la Max era la plantilla vacía: el 16-dic a las 05:19 la sesión «CI sin recompilar» copió la
plantilla encima y, como en los worktrees es un enlace, pisó el original. Con ese fichero la build habría salido sin avisos de
errores. Se archivó con una copia propia del worktree, con la línea `SENTRY_DSN` traída de la Mini. El fichero del árbol
principal de la Max **sigue pisado**: no se tocó. Card [YAL-554](https://linear.app/yala-pe/issue/YAL-554).

## PR con base 2.4 desde el #1486

«En la base» = `git merge-base --is-ancestor`.

| PR | Título | Estado | Commit de merge | En la base | Nuevo en |
|---|---|---|---|---|---|
| #1486 | feat(bandeja): guardar un movimiento detectado como transferencia entre cuentas | mergeado | `e549b4eb7` | sí | build 5 |
| #1487 | Mascota Yala IA: la Gota como componente y el (i) de ayuda con la mascota | mergeado | `03978d665` | sí | build 4 o antes |
| #1488 | fix(pruebas): cinco pruebas viejas en rojo de 2.4 vuelven a verde y discriminan | mergeado | `35b2e3d6c` | sí | build 4 o antes |
| #1489 | Mascota Yala IA en Grupos: empezar, invitar, saldos en el total de Compartido y cuentas claras | mergeado | `5c42a21f6` | sí | build 4 o antes |
| #1490 | Mascota Yala IA en los avisos y tutoriales: permiso de avisos y cabecera de tutoriales | mergeado | `59103db9d` | sí | build 4 o antes |
| #1491 | feat(mascota): Yala IA en la bienvenida, Primeros pasos y el primer registro | mergeado | `bd19a246d` | sí | build 4 o antes |
| #1492 | Mascota Yala IA en el chat: avatar junto a su burbuja, píldoras bajo el saludo y la oreja al dictar | mergeado | `047fa244a` | sí | build 5 |
| #1493 | feat(mascota): Yala IA en vacíos, carga lenta, errores y Ajustes › Yala IA | mergeado | `2467d9913` | sí | build 5 |
| #1494 | Mascota Yala IA en presupuestos, estadísticas, hitos y Yala Pro | mergeado | `26f2e146f` | sí | build 5 |
| #1495 | Yala IA junto al logo en las Live Activities (YAL-454) | mergeado | `21d270b28` | sí | build 4 o antes |
| #1496 | feat(mascota): Yala IA en el (i) de Ajustes, Grupos y el resto | mergeado | `5689e6b04` | sí | build 5 |
| #1497 | feat(mascota): la Gota en los íconos de ayuda de Panel, Planificación, Reportes y formularios | mergeado | `296839b9b` | sí | build 4 o antes |
| #1498 | feat(bandeja): el aviso abre la Bandeja con la fila resaltada y el comercio sale sin prefijo de pasarela | mergeado | `a7bd964ca` | sí | build 5 |
| #1499 | Aviso del pago automático: la vista grande enseña el pago en vez de un recuadro vacío | mergeado | `d7d4165b5` | sí | build 4 o antes |
| #1500 | Barrido de 2.4 antes de la build 3: la subida puede seguir, tres arreglos menores y el check del gateway destrabado | mergeado | `80a98e6cc` | sí | build 4 o antes |
| #1501 | feat(mascota): Bandeja con encabezado compacto y Yala IA en el (i) del título | mergeado | `f8dc22dfd` | sí | build 4 o antes |
| #1502 | Yala 2.4 (3) en TestFlight: versión, inventario y notas de prueba | mergeado | `9d0716694` | sí | build 4 o antes |
| #1503 | Lote L27 · iPad: hojas grandes, fila abierta marcada, vacío centrado y Buscar legible | mergeado | `c1ac0b692` | sí | build 4 o antes |
| #1504 | Texto grande y VoiceOver: importes enteros, botones alcanzables y cifras que se leen | mergeado | `89fea603b` | sí | build 4 o antes |
| #1505 | Pruebas de interfaz estables en iPhone y iPad, y la primera de «Pagos que se repiten» (L26) | mergeado | `c91055028` | sí | build 4 o antes |
| #1506 | Destrabe diario del 15-dic: tres PR de 2.4 al día tras la prueba vencida del gateway | mergeado | `efa94ceed` | sí | build 4 o antes |
| #1507 | Lote L29: miles desde 4 cifras, voseo en es-AR y «Crear mi plan» estable | mergeado | `1199f7a8d` | sí | build 4 o antes |
| #1508 | Pruebas unitarias lentas: siete bajan de 8-32 s a menos de 2,2 s | mergeado | `55bed1058` | sí | build 4 o antes |
| #1509 | Lote L30 · Miles de registros sin congelar | mergeado | `94cac7945` | sí | build 4 o antes |
| #1510 | feat(pro): «Volver a Pro» para quien ya estuvo y comparación de ofertas | mergeado | `a7bd964ca` | sí | build 5 |
| #1511 | feat(grupos): buscar gastos dentro de un grupo · invitar por correo a decisión | mergeado | `a7bd964ca` | sí | build 5 |
| #1512 | Panel de telemetría: sin versiones de prueba, a todo el ancho, gráficas grandes y costo por función de IA | mergeado | `1b1644d55` | sí | build 4 o antes |
| #1513 | fix(nube): la vuelta a iCloud de una cuenta migrada pregunta por lo ajeno; cierre privado de la celda C a cuarentena | mergeado | `8947a4bb2` | sí | build 5 |
| #1514 | CI: compilar las pruebas de un PR sin repetir trabajo | mergeado | `cb44ec125` | sí | build 5 |
| #1515 | Revisión automática de código: set de prueba de /eval-builder (sin corrida) | mergeado | `bfecb942b` | sí | build 4 o antes |
| #1516 | Yala 2.4 (4) en TestFlight: versión, inventario y notas de prueba | mergeado | `6947c5827` | sí | build 5 |
| #1517 | Web en español de Argentina: «Debés» en Grupos, y 2.4 vuelve a verde | mergeado | `8f37a3c62` | sí | build 4 o antes |
| #1518 | Prueba mínima de la revisión de código con IA: no se corrió (falta confirmar créditos extra) | mergeado | `c53e5eea4` | sí | build 5 |
| #1519 | fix(monto,ipad): el monto no pierde teclas con la app trabada; tutoriales, hojas y «Más» en iPad | mergeado | `aa3eb5346` | sí | build 5 |
| #1520 | fix(tests): el tope de tiempo del lote L30 se mide contra la misma máquina | mergeado | `3080b5cd0` | sí | build 5 |
| #1521 | fix(cierre): cerrar sesión ya no se queda mudo contando un historial largo | mergeado | `420a5928b` | sí | build 5 |
| #1522 | Auditoría de Yala web contra la app: mapa de paridad y 23 lotes para encolar | mergeado | `f731afff2` | sí | build 5 |
| #1523 | fix(web): nada se queda colgado ni enseña cifras viejas | mergeado | `6c0f7e2f4` | sí | build 5 |
| #1524 | fix(qa): la cobertura se agrega en fragmentos y los PR de la misma área ya no chocan | mergeado | `0c6ad8fae` | sí | build 5 |
| #1525 | feat(web): Atrás, enlaces y teclado funcionan en todas las pantallas | mergeado | `fc714e981` | sí | build 5 |
| #1526 | fix(monto): el cursor solo se mueve cuando se pide en diez pantallas más (YAL-517, parte 1) | mergeado | `60496eca2` | sí | build 5 |
| #1527 | feat(web): Registros se filtra y se busca como en la app | mergeado | `85984c652` | sí | build 5 |
| #1528 | feat(web): Estadísticas con todos los períodos, subcategorías y filtros | mergeado | `b75565100` | sí | build 5 |
| #1529 | feat(web): Cuotas en Planificación, con compras, préstamos del banco y ventas | mergeado | `4d17ca4e7` | sí | build 5 |
| #1530 | Yala web: abrir una cuenta, la tarjeta de crédito y las archivadas | mergeado | `d073037c2` | sí | build 5 |
| #1531 | Yala web: Personas en Grupos, con lo que debes y te deben a cada una | mergeado | `905f20fde` | sí | build 5 |
| #1532 | fix(monto): el cursor solo se mueve cuando se pide en las otras diez pantallas (YAL-522, parte 2) | mergeado | `f96d593e7` | sí | build 5 |
| #1533 | Yala web: Pagos planificados mes a mes, con calendario y detalle | mergeado | `c98b54a8c` | sí | build 5 |
| #1534 | Integración de 2.4 para la build 5: los 15 PR abiertos, juntos, y los arreglos del barrido | mergeado | `b94cd5335` | sí | build 5 |
| #1535 | Yala web: abrir un presupuesto y ver en qué se fue | mergeado | `087467b9b` | sí | build 5 |
| #1536 | Yala web: cada gasto de grupo con su reparto, buscar y leer bien en celular | mergeado | `37c1baf81` | sí | build 5 |
| #1537 | Yala web: respeta cómo tienes configurada tu app | mergeado | `61cfc212b` | sí | build 5 |
| #1538 | Yala web: Tendencias con saldo, agrupación y comparación | mergeado | `93f56ccb2` | sí | build 5 |
| #1539 | Yala web: Metas de ahorro en Planificación | mergeado | `433fb187f` | sí | build 5 |
| #1540 | Yala web: la Bandeja dice de dónde viene cada gasto y qué le falta | mergeado | `b4cc1d9bf` | sí | build 5 |
| #1541 | Yala web: detalle completo del registro, calendario y exportar a Excel | mergeado | `4aff2f6c4` | sí | build 5 |
| #1542 | Barrido de 2.4 antes de la build 5: la subida puede seguir | mergeado | `c13627fa3` | sí | build 5 |

## Cards hechas desde la build 4

| Card | Qué | PR | En la base |
|---|---|---|---|
| YAL-448 | Yala IA en el chat | #1492 | sí |
| YAL-453 | Yala IA en presupuestos, estadísticas, hitos y Pro | #1494 | sí |
| YAL-456 | (i) de Ajustes, Grupos y el resto | #1496 | sí |
| YAL-362 | Guardar como transferencia desde la Bandeja | #1486 | sí |
| YAL-364, YAL-363 | El aviso abre la Bandeja; comercio sin pasarela | #1498 | sí |
| YAL-41, YAL-46 | «Volver a Pro»; comparación de ofertas | #1510 | sí |
| YAL-13 | Buscar dentro de un grupo | #1511 | sí |
| YAL-26 | Vuelta a iCloud de una cuenta migrada | #1513 | sí |
| YAL-39 | CI sin recompilar | #1514 | sí |
| YAL-482, YAL-483, YAL-484, YAL-486 | Monto sin perder teclas; iPad | #1519 | sí |
| YAL-488, YAL-121 | Cerrar sesión con historial largo | #1521 | sí |
| YAL-523 | Cobertura en fragmentos | #1524 | sí |
| YAL-517 | Monto, parte 1 | #1526 | sí |
| YAL-522 | Monto, parte 2 | #1532 | sí |
| YAL-514 | Prueba de tiempo del lote L30 | #1520 | sí |
| YAL-481 | Subida de la build 4 | #1516 | sí |
| YAL-524 | Barrido antes de la build 5 | #1542 | sí |
| YAL-526, YAL-528 a YAL-542 | Yala web, 16 cards | #1522, #1523, #1525, #1527 a #1531, #1533, #1535 a #1541 | sí, sin efecto en la app |
| YAL-53 | Cierre de la sesión privada colgado en dos pruebas | #1513, #1521 | sí |

## Para la build 6

- #1543, el Panel de Yala web, se abrió a las 05:17 y entró durante la subida, con la base ya elegida. Solo toca
  la web: no cambia la app.
