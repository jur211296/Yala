# TestFlight 2.4 build 1 — inventario

Medido el 11-dic-2026 desde las 12:26 (Lima), en la Max, sobre `origin/2.4` en `c7e1b5d31` (merge del barrido, parte B).
Todo en solo lectura: esta sesión no desplegó nada.

## Veredicto

**Se subió Yala 2.4 (1)**, archivada sobre el commit de versión de esta rama (base `origin/2.4` en `c7e1b5d31`).

- **Archivado y preflight:** `asc xcode archive` (firma automática con `-allowProvisioningUpdates`) y
  `scripts/asc-preflight.sh` → OK. App y cuatro extensiones en 2.4 (1) según `plutil`;
  `YalaNotificacionSinDuplicar.appex` dentro de `PlugIns/` y firmada (`codesign --verify --deep --strict`).
- **Sentry:** el post-action subió los 5 dSYM y asoció los commits a `com.jurgenschmidt.yala@2.4+1`; la pasada a mano
  confirmó «all files are on the server».
- **App Store Connect:** subida a las 13:19 (Lima) con `asc xcode export --wait`; procesada `VALID`, cifrado exento. Ya
  está en el grupo «Test interno» (recibe todas las builds, 2 testers, los mismos de 2.3.1). «Qué probar» cargado en
  es-MX desde `notas-que-probar.txt`.
- **Aviso del exportado, no frena:** Xcode no pudo subir a Apple los símbolos de `Sentry.framework` (el paquete de Sentry
  no trae su dSYM). Los de Yala sí están en Sentry.

- **Barrido, parte A** (`docs/qa/barrido-2-4-build-1/parte-a/informe.md`): «La subida puede seguir (parte A): sí». Un
  hallazgo de gravedad baja (los chips de Planificación).
- **Barrido, parte B** (`docs/qa/barrido-2-4-build-1/parte-b/informe.md`): «no», solo por los dos fallos ×100 al editar
  ventas y compras en cuotas con región de punto de miles. Jürgen decidió el 11-dic subir la build 1 igual y arreglarlos
  en la build 2. El tercer hallazgo (la curva proyectada) es de gravedad baja. No hay otro bloqueante.
- **Número:** `asc builds next-build-number --app 6758253109 --version 2.4 --platform IOS` → 1 (ninguna build previa
  de 2.4). `MARKETING_VERSION` 2.4 y `CURRENT_PROJECT_VERSION` 1 en los 28 bloques.

## Despliegues, medidos

Primera medición (12:27–12:35): faltaba todo en producción, así que la subida esperó. Dan desplegó con la autorización
de Jürgen del 9-dic y avisó «despliegues listos»; la segunda medición, en solo lectura, cuadra en las tres piezas.

| Pieza | Cómo | 12:30 | Tras el aviso de Dan |
|---|---|---|---|
| iCloud Producción, `iCloud.com.jurgenschmidt.yala` | `xcrun cktool export-schema --environment production` | faltaban 17 campos y el tipo `CD_SavingsGoal` | **están los 18**; solo altas (ninguna línea quitada) |
| iCloud Producción, `iCloud.com.jurgenschmidt.yala.dev` | igual | faltaban los mismos 18 | **están los 18**; solo altas |
| iCloud Development, los dos contenedores | `export-schema --environment development` | solo `CD_Budget.CD_limitRule*` | coincide con Producción |
| Supabase producción, columnas de 2.4 | `information_schema.columns` (conector de Supabase, solo `select`) | ninguna existía | **las 21 columnas** de g43_01, g44_01, cuotas_2_4, metas_2_4, prestamos_2_4 y ventas_cuotas_2_4, y la tabla `savings_goals` con RLS |
| Supabase producción, g42_01 | cuerpo de `claim_account` | — | lleva la rama `recutover` |
| Worker del gateway, staging y producción | `/config` → `sync.manifestVersion` / `sync.groupsManifestVersion` | 14 / 4 | **18 / 5**, igual que `capability_manifest.json` y `group_capability_manifest.json` |

Con iCloud desplegado, esta sesión re-exportó los cuatro `Cloudkit Schemas/yala*.ckdb` y vació
`PersonalCloudKitSchemaParityTests.pendingProductionDeploy`, como pide el propio test: sin eso `scripts/asc-preflight.sh`
frena la subida aunque Producción ya tenga los campos.

## PR con base 2.4 desde el #1413 (26)

Los 26 están mergeados y dentro de `origin/2.4` (`git merge-base --is-ancestor`). Ninguno abierto.

| PR | Dentro | Título |
|---|---|---|
| [#1413](https://github.com/jur211296/Yala/pull/1413) | sí | La rama de trabajo pasa de 2.3.1 a 2.4 (CI, nocturna y docs) |
| [#1414](https://github.com/jur211296/Yala/pull/1414) | sí | 1.0 entra en 2.4 tras el cierre de 2.3.1 |
| [#1415](https://github.com/jur211296/Yala/pull/1415) | sí | La rama 2.3.1 se borra y sale de la CI y de las guías |
| [#1416](https://github.com/jur211296/Yala/pull/1416) | sí | Avisos 2.4 parte 3: el recordatorio de deuda cuenta desde que registraste el movimiento |
| [#1417](https://github.com/jur211296/Yala/pull/1417) | sí | Asistente de pago planificado: la tarjeta del resumen muestra el logo elegido |
| [#1418](https://github.com/jur211296/Yala/pull/1418) | sí | Nube: lo borrado en el segundo teléfono antes del relevo ya no vuelve (opción C) |
| [#1419](https://github.com/jur211296/Yala/pull/1419) | sí | Maquetas 2.ª vuelta: Planificados, Cuotas y Metas en Planificación |
| [#1420](https://github.com/jur211296/Yala/pull/1420) | sí | Presupuestos y avisos con IA, lote 1: cada gasto y cada presupuesto dicen cómo cierran el mes |
| [#1421](https://github.com/jur211296/Yala/pull/1421) | sí | Destrabe diario del 9-dic (docs) |
| [#1422](https://github.com/jur211296/Yala/pull/1422) | sí | Conciliar la cuenta con el estado de cuenta del banco |
| [#1423](https://github.com/jur211296/Yala/pull/1423) | sí | Presupuestos con IA, lote 2: el límite puede seguir lo que ganas o lo que gastas |
| [#1424](https://github.com/jur211296/Yala/pull/1424) | sí | Presupuestos con IA, lote 3: sugerencias, «Presupuestos para ti» y avisos inteligentes |
| [#1425](https://github.com/jur211296/Yala/pull/1425) | sí | Maquetas: ventas en cuotas |
| [#1426](https://github.com/jur211296/Yala/pull/1426) | sí | Préstamos con personas: Le presté / Me prestó, abonos y saldo |
| [#1427](https://github.com/jur211296/Yala/pull/1427) | sí | Cuentas: uso del límite, widget «Tu gasto del mes», Ajustes › Cuentas y formulario con vista previa |
| [#1428](https://github.com/jur211296/Yala/pull/1428) | sí | Cuentas: cambiar la divisa enseña el avance y se puede cancelar |
| [#1429](https://github.com/jur211296/Yala/pull/1429) | sí | Presupuestos con IA, lote 4: la regla del límite viaja por la nube, «≈» y «Ajustar a» |
| [#1430](https://github.com/jur211296/Yala/pull/1430) | sí | Marketing: guía de piezas (docs) |
| [#1431](https://github.com/jur211296/Yala/pull/1431) | sí | Cuotas: compras en cuotas con tarjeta y préstamos del banco |
| [#1432](https://github.com/jur211296/Yala/pull/1432) | sí | Destrabe diario del 10-dic (docs) |
| [#1433](https://github.com/jur211296/Yala/pull/1433) | sí | Maquetas de la vista Más |
| [#1434](https://github.com/jur211296/Yala/pull/1434) | sí | Metas: ahorros atados a tus cuentas y «Para metas» en el Flujo de caja |
| [#1435](https://github.com/jur211296/Yala/pull/1435) | sí | Vista Más con dos accesos grandes y secciones en filas |
| [#1436](https://github.com/jur211296/Yala/pull/1436) | sí | Ventas en cuotas: lo que te pagan por algo que vendiste |
| [#1437](https://github.com/jur211296/Yala/pull/1437) | sí | Barrido QA de 2.4, parte A |
| [#1438](https://github.com/jur211296/Yala/pull/1438) | sí | Barrido QA de 2.4, parte B |

## Cards de la versión 2.4 (253)

- **120 done.** Citan 58 PR. Todos están mergeados y dentro de `origin/2.4`, salvo cinco que no son de la app:
  - El roadmap de 2.4 ([#1284](https://github.com/jur211296/Yala/pull/1284)) y la prueba de recarga en caliente
    ([#1301](https://github.com/jur211296/Yala/pull/1301)) se mergearon en la rama 2.4 anterior; sus ficheros sí
    están en `origin/2.4`. Solo docs y capturas.
  - [#1410](https://github.com/jur211296/Yala/pull/1410) (nube, opción B) se cerró sin merge porque lo sustituyó
    el #1418, que está dentro.
  - [#668](https://github.com/jur211296/Yala/pull/668) y [#1267](https://github.com/jur211296/Yala/pull/1267) son
    PR viejos cerrados que la card cita como contexto.
  - 18 cards done no enlazan PR (decisiones, mediciones, docs).
- **7 en curso.** Cinco ya tienen su PR dentro (conciliador, cuentas ×2, presupuesto que sigue ingresos o gastos,
  nube); «Pruebas filtradas que reusan la compilación» es de proceso, no de la app; la séptima es esta subida.
- **12 en qa.** Esperan un despliegue de Dan, una decisión de Jürgen o el arreglo ×100 (ventas en cuotas). Su código ya
  está dentro.
- **4 bloqueadas y 3 listas para lanzar** (los dos arreglos ×100 y el lote L13 de Cuentas): **no entran en la build 1**.
- **107 en backlog**: no entran en la build 1.
