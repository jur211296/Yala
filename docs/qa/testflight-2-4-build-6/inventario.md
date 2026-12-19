# TestFlight 2.4 build 6 · inventario

Medido el 18-dic-2026 desde las 21:55 (Lima), en la Mini. Base: `0414da9c6` (`origin/2.4`, merge de #1596) más el commit
de versión de esta rama. Todo en solo lectura: esta sesión no desplegó nada.

## Veredicto

**Subida.** Yala 2.4 (6) está en TestFlight para «Test interno», con Sentry activo, el preflight en OK, la app y las
cuatro extensiones firmadas en 2.4 (6) y las notas de «Qué probar» en es-MX. Estado en App Store Connect: ver
«Subida, continuación del 18-dic».

Lo que frenaba la primera sesión era el campo `CD_installmentPrepaidCount` (INT64, en `CD_TransactionItem`), que la build
escribe al adelantar cuotas (#1594) y Production no tenía. Dan lo desplegó a Production en los dos contenedores
(`iCloud.com.jurgenschmidt.yala` y `.yala.dev`) y Jürgen dio el GO a las 22:46.

## Subida, continuación del 18-dic (22:49 Lima, Mini)

- **iCloud Production, medido** (`xcrun cktool export-schema --environment production`, 22:53): el campo está en los
  dos contenedores, en `CD_TransactionItem`, y es la única diferencia con los `.ckdb` de Production del repo. Development
  coincide con Production y con el repo. Los dos `.ckdb` de Production se re-exportaron y `pendingProductionDeploy` quedó
  vacío; `PersonalCloudKitSchemaParityTests` en verde (7 casos, `test-without-building`).
- **Base archivada:** `origin/2.4` = `7315606bb` (merge de #1595, «Seleccionar todo» de la Bandeja) más los tres commits
  de esta rama (versión, checkpoint y esquemas). Un solo rebase, a las 22:55; 2.4 no se movió hasta el archivado.
- **Fuera de la base:** #1601 (lote nocturno: pruebas rápidas, cuarentena y una prueba de interfaz estable), abierto con
  auto-merge. No toca la app (solo `YalaTests/`, `YalaUITests/`, `qa/` y docs): nada cambia para quien prueba.
- **Compilación:** `Yala` (Debug) y `Yala Dev` (compilación de pruebas) en verde. Sin pruebas de interfaz: ninguna clase
  pasa por lo tocado.
- **Archivado:** `asc xcode archive` (Release, `generic/platform=iOS`, `-allowProvisioningUpdates`), **ARCHIVE SUCCEEDED**.
  `Yala.app` y `YalaNotificacionAprobar`, `YalaNotificacionSinDuplicar`, `YalaShare` y `YalaWidgetsExtension` en 2.4 (6)
  (`plutil`), firmadas (`codesign --verify --strict`, la app con `--deep`).
- **Preflight** (`bash scripts/asc-preflight.sh` sobre el `.xcarchive`), salida literal:

```
✅ OPENAI_API_KEY ausente del binario.
✅ EXCHANGE_RATE_API_KEY ausente del binario.
✅ SENTRY_DSN presente en el binario.
✅ Sin campos de iCloud pendientes de desplegar.

✅ Pre-flight OK — el build es seguro para subir.
```

- **Sentry:** el post-action subió los 5 dSYM y asoció los commits a `com.jurgenschmidt.yala@2.4+6`.
- **App Store Connect:** `asc xcode export --wait` → **EXPORT SUCCEEDED**. Aviso del exportado, no frena: el de siempre,
  los símbolos de `Sentry.framework`. Ninguno nuevo.
- **TestFlight:** build `82ad3996` procesada **VALID** a las 23:40 (subida 23:37), cifrado `exempt`, `IN_BETA_TESTING` para «Test interno» (ese grupo tiene acceso a todas las builds: no admite asignación a mano). «Qué probar» en es-MX pegado desde `notas-que-probar.txt`, sin cambios.

## Despliegues, medidos en solo lectura

| Pieza | Cómo | Resultado |
|---|---|---|
| iCloud, Production y Development | `xcrun cktool export-schema`, contenedores `yala` y `yala.dev`, 21:56 | **Faltaba `CD_installmentPrepaidCount`** en los cuatro entornos. A las 22:00 se importó a Development (solo ese campo). **Re-medido a las 22:53: ya está en Production de los dos**, desplegado por Dan. Production es igual a `Cloudkit Schemas/*-production.ckdb` |
| `@Model` cambiados | `git diff c13627fa3 origin/2.4 -- Yala/Models` | Un campo guardado nuevo: `TransactionItem.installmentPrepaidCount` (#1594). `Subcategory.effectiveIconName` es calculado |
| `pendingProductionDeploy` | `PersonalCloudKitSchemaParityTests` | Traía ese campo; en la continuación quedó vacío y el preflight pasa |
| Supabase, lo que usa la app | `git diff c13627fa3 origin/2.4 -- '*.sql'` | `web8_02_cuotas_adelanto.sql` (columna `installment_prepaid_count`). La app solo la manda si el servidor anuncia el manifiesto 19, así que **no frena la app** |
| Supabase, lo que usa la web | El mismo diff, en `webapp/supabase/` | Nuevos de Dan: `web6_01`, `web7_01` a `web7_05`, `web8_01`, `web8_02`; cambiado `web5_01`. No se midió si están aplicados: esta sesión no tiene acceso a la base |
| Worker del gateway | `GET /config` de producción y staging, 22:05 | `manifestVersion` **18** y `groupsManifestVersion` 5 en los dos. El repo va en 19 (`capability_manifest.json`) y 5: falta desplegar el Worker v19 (orden de #1594: SQL primero, Worker después). De Dan |
| Invitar a un grupo por correo | `GET /config` → `groups.inviteByEmail` | **`true` en producción y en staging.** El barrido lo daba apagado; hoy está encendido |
| Tarjeta del correo del banco (Live Activity) | `gateway/wrangler.toml` | `LIVEACTIVITY_CORREO = "off"` en staging y producción. La parte de la app viene; el servidor no la enciende |
| D1 del gateway | `gateway/migrations/0010_correo_tarjeta.sql`, `0011_conciliador_web_uso.sql` | Nuevas. 0010 solo se usa con la tarjeta del correo encendida; 0011, solo el Worker de la web. No frenan la app. De Dan |

**Para Dan, no frena la app:** las migraciones de `webapp/supabase/` de la web, `web8_02_cuotas_adelanto.sql` seguido del
Worker v19 (sin eso, una cuota adelantada no viaja en Modo Nube a la web ni a otros dispositivos), y las D1 0010 y 0011.

## Compilación y preflight (primera sesión, frenada por iCloud)

- **Compilación:** `xcodebuild build -scheme Yala -configuration Release -destination 'generic/platform=iOS'
  CODE_SIGNING_ALLOWED=NO`, con DerivedData propio en disco local. **BUILD SUCCEEDED** en 12 min, sin errores. Sin firmar a
  propósito: un archivado habría disparado el post-action que sube los dSYM a Sentry y abierto la release
  `com.jurgenschmidt.yala@2.4+6` con un binario que no va a TestFlight.
- **Versiones** (`plutil`): `Yala.app` 2.4 (6); `YalaNotificacionAprobar`, `YalaNotificacionSinDuplicar`, `YalaShare` y
  `YalaWidgetsExtension` 2.4 (6), las cuatro dentro de `PlugIns/`. La firma (`codesign --verify`) se comprueba en el
  archivado de la continuación.
- **Preflight** (`bash scripts/asc-preflight.sh` sobre ese `Yala.app`), salida literal:

```
✅ OPENAI_API_KEY ausente del binario.
✅ EXCHANGE_RATE_API_KEY ausente del binario.
✅ SENTRY_DSN presente en el binario.
❌ Campos de iCloud sin desplegar a Production (pendingProductionDeploy):
     "CD_TransactionItem: falta CD_installmentPrepaidCount INT64"
   Despliégalos (docs/cloudkit-schema-diff-2.1.md §3-§6) y retíralos de la lista antes de subir.

🚫 Pre-flight FALLÓ — NO subas este build a App Store Connect.
```

## Lo que no viene

Nada de la app queda fuera. #1595 entró antes del archivado; #1601 no toca la app.

## PR con base 2.4 desde la build 5

Los mergeados después de #1545 (`35a2d9e5d`, 17-dic 17:11 Lima) más los abiertos, medidos a las 22:00 del 18-dic.
«En la base» = el commit de merge es ancestro de `0414da9c6`.

| PR | Qué es | Estado | Commit de merge | En la base |
|---|---|---|---|---|
| [#1554](https://github.com/jur211296/Yala/pull/1554) | Pulido chico de 2.4: chip de Planificación a la vista, signo de la hoja de la cuenta, regla del reloj y gancho | mergeado | `0f5bcceba` | sí |
| [#1555](https://github.com/jur211296/Yala/pull/1555) | Grupos: invitar miembros por correo (envío apagado hasta configurarlo) | mergeado | `0b1715598` | sí |
| [#1558](https://github.com/jur211296/Yala/pull/1558) | El gasto del correo del banco abre una tarjeta y, a los 5 minutos, el aviso que se aprueba · servidor (YAL-560) | mergeado | `cf5f181f8` | sí |
| [#1559](https://github.com/jur211296/Yala/pull/1559) | Prueba mínima de la revisión de código con IA: 2 de 3 errores encontrados | mergeado | `6b5d88ee1` | sí |
| [#1560](https://github.com/jur211296/Yala/pull/1560) | feat(live-activities): tarjeta del correo del banco en la pantalla bloqueada y aviso con pulsación larga | mergeado | `eb82ede9e` | sí |
| [#1561](https://github.com/jur211296/Yala/pull/1561) | feat(web): base SQL y Worker para la escritura directa (YAL-573, 1/9) | mergeado | `6e0dc786b` | sí |
| [#1562](https://github.com/jur211296/Yala/pull/1562) | Yala web: registrar, editar y borrar registros directo en la nube (2/9) | mergeado | `3e7c0286b` | sí |
| [#1563](https://github.com/jur211296/Yala/pull/1563) | Conciliador en tarjetas de crédito · parte 1: ciclo de corte, dos monedas y cuotas (motor) | mergeado | `ee86e4ed2` | sí |
| [#1564](https://github.com/jur211296/Yala/pull/1564) | Destrabe diario del 17-dic: el PR de pulido chico de 2.4 vuelve a correr el CI | mergeado | `806823e8e` | sí |
| [#1565](https://github.com/jur211296/Yala/pull/1565) | Yala web: aprobar, editar y descartar borradores en la Bandeja (escritura directa 3/9) | mergeado | `062963acd` | sí |
| [#1566](https://github.com/jur211296/Yala/pull/1566) | Yala web: crear, editar, archivar y ordenar cuentas, categorías, subcategorías y etiquetas (escritura directa 4/9) | mergeado | `5803beb3c` | sí |
| [#1567](https://github.com/jur211296/Yala/pull/1567) | Yala web: crear, editar y borrar presupuestos, metas de ahorro y pagos planificados (escritura directa 5/9) | mergeado | `bdf3da799` | sí |
| [#1568](https://github.com/jur211296/Yala/pull/1568) | Yala web IA 6/9: puerta de IA en el gateway y el Worker (sesión web, plan Pro, cuota por cuenta) | mergeado | `c0e21e386` | sí |
| [#1569](https://github.com/jur211296/Yala/pull/1569) | Yala web IA 7/9: chat de Yala IA con sugerencias y cuota | mergeado | `64e013511` | sí |
| [#1570](https://github.com/jur211296/Yala/pull/1570) | feat(web): apuntar con IA por texto, foto o boleta y voz (YAL-580, 8/9) | mergeado | `f6f19aba5` | sí |
| [#1571](https://github.com/jur211296/Yala/pull/1571) | Yala web IA 9/9: análisis de Yala IA en Panel, Estadísticas y Presupuestos | mergeado | `c4117fd50` | sí |
| [#1572](https://github.com/jur211296/Yala/pull/1572) | feat(conciliador): tarjetas de crédito con ciclo, dos monedas y cuotas (YAL-566, 2/2) | mergeado | `8f4f738cf` | sí |
| [#1573](https://github.com/jur211296/Yala/pull/1573) | feat(web): importar registros desde CSV o Excel (paridad 1/9) | mergeado | `84e7723ef` | sí |
| [#1574](https://github.com/jur211296/Yala/pull/1574) | Bandeja: ícono real en la píldora, avisos en tarjetas y deslizar con color | mergeado | `dcd4f26f3` | sí |
| [#1575](https://github.com/jur211296/Yala/pull/1575) | Yala web paridad 2/9: conciliar cuentas y tarjetas con su estado de cuenta en PDF | mergeado | `aade0ea74` | sí |
| [#1576](https://github.com/jur211296/Yala/pull/1576) | feat(web): favoritos para registrar en un toque (paridad 3/9) | mergeado | `8c12dc425` | sí |
| [#1577](https://github.com/jur211296/Yala/pull/1577) | feat(web): dividir una boleta ítem por ítem, a mano o con foto o voz (paridad 4/9) | mergeado | `55ae6e596` | sí |
| [#1578](https://github.com/jur211296/Yala/pull/1578) | Yala web paridad 5/9: gestionar Grupos, sus gastos, pagos y miembros | mergeado | `f87375f0e` | sí |
| [#1579](https://github.com/jur211296/Yala/pull/1579) | feat(web): crear, editar y quitar compras en cuotas (paridad 6/9) | mergeado | `8d55707dc` | sí |
| [#1580](https://github.com/jur211296/Yala/pull/1580) | Yala web paridad 7/9: personalizar Panel, preferencias y perfil | mergeado | `5cead2eaa` | sí |
| [#1581](https://github.com/jur211296/Yala/pull/1581) | feat(web): correo del banco, reglas de captura y notificaciones (paridad 8/9) | mergeado | `8df11a8b9` | sí |
| [#1582](https://github.com/jur211296/Yala/pull/1582) | fix(web): la hora del editor de notificaciones con la letra de la hoja (paridad 8/9) | mergeado | `972f5e42e` | sí |
| [#1583](https://github.com/jur211296/Yala/pull/1583) | feat(web): alta de cuenta nueva desde la web (paridad 9/9) | mergeado | `342325b53` | sí |
| [#1584](https://github.com/jur211296/Yala/pull/1584) | Release: la subida se frena si la build sale sin avisos de errores (Sentry), y la Max recupera su configuración | mergeado | `d1db1cbd4` | sí |
| [#1585](https://github.com/jur211296/Yala/pull/1585) | Grupos: el correo de invitación con el logo y la identidad de Yala | mergeado | `47cdb5b01` | sí |
| [#1586](https://github.com/jur211296/Yala/pull/1586) | La web, Yala IA y el conector cuentan como el iPhone el «Usar» de una meta y la venta que me devuelven | mergeado | `eebecf9a7` | sí |
| [#1587](https://github.com/jur211296/Yala/pull/1587) | Avisos que llegan de la nube se reprograman, monto de la isla del correo según la región y prueba estable del límite de tarjeta | mergeado | `e17b8e962` | sí |
| [#1588](https://github.com/jur211296/Yala/pull/1588) | Conciliador en tarjeta: el vacío y el aviso de páginas dicen «ciclo», no «mes» | mergeado | `4806576ac` | sí |
| [#1589](https://github.com/jur211296/Yala/pull/1589) | Yala web: una boleta dividida queda como un solo gasto de grupo con reparto exacto | mergeado | `4f667995a` | sí |
| [#1590](https://github.com/jur211296/Yala/pull/1590) | Yala web: conciliador con 1 gratis al mes y Pro después, saldo inicial al crear cuenta y aviso si falla un envío de grupo | mergeado | `70eacc00e` | sí |
| [#1591](https://github.com/jur211296/Yala/pull/1591) | Ahorro hacia metas y necesidad puesta a mano: iPhone y web cuentan igual (YAL-557, YAL-567) | mergeado | `9d73a2aa6` | sí |
| [#1592](https://github.com/jur211296/Yala/pull/1592) | Revisión con IA: REVIEW.md, 17 casos de evaluación y los dos hallazgos reales arreglados | mergeado | `7fe6ffc47` | sí |
| [#1593](https://github.com/jur211296/Yala/pull/1593) | Revisión del paywall de Yala (iOS y web) y propuestas visuales | mergeado | `60b6fce52` | sí |
| [#1594](https://github.com/jur211296/Yala/pull/1594) | Cuotas: adelantar cuotas de una compra en cuotas con tarjeta (iOS + sync v19 + SQL) | mergeado | `2a387a43d` | sí |
| [#1595](https://github.com/jur211296/Yala/pull/1595) | Bandeja: «Seleccionar todo» mira los borradores visibles, no cuántos hay elegidos | mergeado (antes del archivado) | `7315606bb` | sí, en la base archivada |
| [#1601](https://github.com/jur211296/Yala/pull/1601) | Lote nocturno 2.4: pruebas rápidas, cuarentena vencida y saldo inicial en cuotas (no toca la app) | abierto, auto-merge, al archivar | — | no |
| [#1596](https://github.com/jur211296/Yala/pull/1596) | Cuotas web: adelantar cuotas de una compra con tarjeta, al céntimo con el iPhone (YAL-606) | mergeado | `0414da9c6` | sí |
| [#1597](https://github.com/jur211296/Yala/pull/1597) | Destrabe de los PR abiertos de 2.4 antes de la build 6 (nota de cierre) | mergeado | `8cb7adad2` | sí |
| [#1598](https://github.com/jur211296/Yala/pull/1598) | docs(marketing): semana 10 de redes y decisiones de comunicación simple | mergeado | `d57f30c9d` | sí |
| [#1599](https://github.com/jur211296/Yala/pull/1599) | Barrido QA de 2.4 antes de la build 6: la subida puede seguir tras desplegar un campo de iCloud | mergeado | `e6291e609` | sí |

## Cards de Yala cerradas desde la build 5

Las 46 cards de Linear del equipo Yala que pasaron a Done entre el merge de #1545 y las 22:00 del 18-dic.

| Card | Qué es | Cerrada (UTC) |
|---|---|---|
| [YAL-556](https://linear.app/yala-pe/issue/YAL-556/ci-las-pruebas-de-la-app-se-quedan-sin-tiempo-en-la-imagen-nueva-de) | CI: las pruebas de la app se quedan sin tiempo en la imagen nueva de GitHub | 2026-12-17 |
| [YAL-519](https://linear.app/yala-pe/issue/YAL-519/correr-la-prueba-minima-de-la-revision-de-codigo-con-ia-solo-con-el) | Correr la prueba mínima de la revisión de código con IA (solo con el plan) | 2026-12-18 |
| [YAL-573](https://linear.app/yala-pe/issue/YAL-573/yala-web-base-sql-rpcs-cerradas-y-worker-para-escritura-directa-19) | Yala web: base SQL, RPCs cerradas y Worker para escritura directa (1/9) | 2026-12-18 |
| [YAL-574](https://linear.app/yala-pe/issue/YAL-574/yala-web-crear-editar-y-borrar-movimientos-directo-en-la-nube-29) | Yala web: crear, editar y borrar movimientos directo en la nube (2/9) | 2026-12-18 |
| [YAL-565](https://linear.app/yala-pe/issue/YAL-565/conciliador-en-tarjetas-de-credito-parte-1-ciclo-de-corte-dos-monedas) | Conciliador en tarjetas de crédito · Parte 1: ciclo de corte, dos monedas y cuo… | 2026-12-18 |
| [YAL-594](https://linear.app/yala-pe/issue/YAL-594/destrabe-nocturno-de-yala-relanzar-ci-del-pr-de-pulido-chico-de-24-17) | Destrabe nocturno de Yala: relanzar CI del PR de pulido chico de 2.4 (17-dic) | 2026-12-18 |
| [YAL-575](https://linear.app/yala-pe/issue/YAL-575/yala-web-aprobar-editar-y-descartar-borradores-en-bandeja-39) | Yala web: aprobar, editar y descartar borradores en Bandeja (3/9) | 2026-12-18 |
| [YAL-577](https://linear.app/yala-pe/issue/YAL-577/yala-web-crear-y-editar-presupuestos-metas-y-pagos-directo-59) | Yala web: crear y editar presupuestos, metas y pagos directo (5/9) | 2026-12-18 |
| [YAL-578](https://linear.app/yala-pe/issue/YAL-578/yala-web-ia-puerta-de-ia-en-gateway-y-worker-con-sesion-web-y-pro-69) | Yala web IA: puerta de IA en gateway y Worker con sesion web y Pro (6/9) | 2026-12-18 |
| [YAL-579](https://linear.app/yala-pe/issue/YAL-579/yala-web-ia-pantalla-de-chat-conectada-a-chatexplore-79) | Yala web IA: pantalla de chat conectada a chat.explore (7/9) | 2026-12-18 |
| [YAL-580](https://linear.app/yala-pe/issue/YAL-580/yala-web-ia-captura-inteligente-por-texto-foto-y-voz-89) | Yala web IA: captura inteligente por texto, foto y voz (8/9) | 2026-12-18 |
| [YAL-581](https://linear.app/yala-pe/issue/YAL-581/yala-web-ia-insights-tendencias-hormiga-y-sugerencias-de-presupuesto) | Yala web IA: insights, tendencias, hormiga y sugerencias de presupuesto (9/9) | 2026-12-18 |
| [YAL-566](https://linear.app/yala-pe/issue/YAL-566/conciliador-en-tarjetas-de-credito-parte-2-pantallas-de-doble-moneda-y) | Conciliador en tarjetas de crédito · Parte 2: pantallas de doble moneda y cuota… | 2026-12-18 |
| [YAL-582](https://linear.app/yala-pe/issue/YAL-582/yala-web-paridad-importar-archivos-csv-y-excel-directo-a-la-nube-19) | Yala web paridad: importar archivos CSV y Excel directo a la nube (1/9) | 2026-12-18 |
| [YAL-591](https://linear.app/yala-pe/issue/YAL-591/bandeja-y-formularios-mostrar-el-icono-real-de-la-subcategoria-en-la) | Bandeja y formularios: mostrar el ícono real de la subcategoría en la píldora d… | 2026-12-18 |
| [YAL-592](https://linear.app/yala-pe/issue/YAL-592/bandeja-avisos-alinear-las-filas-como-tarjetas-individuales-coherentes) | Bandeja · Avisos: alinear las filas como tarjetas individuales coherentes con P… | 2026-12-18 |
| [YAL-593](https://linear.app/yala-pe/issue/YAL-593/bandeja-avisos-corregir-el-boton-blanco-vacio-al-deslizar-para) | Bandeja · Avisos: corregir el botón blanco vacío al deslizar para descartar (y… | 2026-12-18 |
| [YAL-583](https://linear.app/yala-pe/issue/YAL-583/yala-web-paridad-conciliador-de-estados-de-cuenta-pdf-y-tarjetas-29) | Yala web paridad: conciliador de estados de cuenta PDF y tarjetas (2/9) | 2026-12-18 |
| [YAL-584](https://linear.app/yala-pe/issue/YAL-584/yala-web-paridad-favoritos-y-plantillas-de-gastos-en-un-toque-39) | Yala web paridad: favoritos y plantillas de gastos en un toque (3/9) | 2026-12-18 |
| [YAL-585](https://linear.app/yala-pe/issue/YAL-585/yala-web-paridad-dividir-boleta-manual-y-con-fotovoz-ia-49) | Yala web paridad: dividir boleta manual y con foto/voz IA (4/9) | 2026-12-18 |
| [YAL-586](https://linear.app/yala-pe/issue/YAL-586/yala-web-paridad-gestion-completa-de-grupos-y-miembros-59) | Yala web paridad: gestion completa de Grupos y miembros (5/9) | 2026-12-18 |
| [YAL-587](https://linear.app/yala-pe/issue/YAL-587/yala-web-paridad-crear-editar-y-cerrar-compras-en-cuotas-69) | Yala web paridad: crear, editar y cerrar compras en cuotas (6/9) | 2026-12-18 |
| [YAL-588](https://linear.app/yala-pe/issue/YAL-588/yala-web-paridad-personalizar-panel-preferencias-y-perfil-79) | Yala web paridad: personalizar Panel, preferencias y perfil (7/9) | 2026-12-18 |
| [YAL-589](https://linear.app/yala-pe/issue/YAL-589/yala-web-paridad-correo-automatico-de-bancos-y-alertas-89) | Yala web paridad: correo automatico de bancos y alertas (8/9) | 2026-12-18 |
| [YAL-590](https://linear.app/yala-pe/issue/YAL-590/yala-web-paridad-onboarding-y-alta-de-cuenta-desde-cero-en-web-99) | Yala web paridad: onboarding y alta de cuenta desde cero en web (9/9) | 2026-12-18 |
| [YAL-554](https://linear.app/yala-pe/issue/YAL-554/restaurar-la-configuracion-de-la-max-y-que-la-subida-avise-si-falta-la) | Restaurar la configuración de la Max y que la subida avise si falta la clave de… | 2026-12-18 |
| [YAL-562](https://linear.app/yala-pe/issue/YAL-562/grupos-correo-de-invitacion-con-estilo-yala-logo-e-identidad) | Grupos: correo de invitación con estilo Yala (logo e identidad) | 2026-12-18 |
| [YAL-527](https://linear.app/yala-pe/issue/YAL-527/la-web-tu-ia-y-el-conector-cuentan-mal-los-gastos-que-salen-de-una) | La web, tu IA y el conector cuentan mal los gastos que salen de una meta y los… | 2026-12-18 |
| [YAL-600](https://linear.app/yala-pe/issue/YAL-600/live-activity-del-correo-del-banco-el-monto-corto-de-la-isla-sigue-la) | Live Activity del correo del banco: el monto corto de la isla sigue la región d… | 2026-12-18 |
| [YAL-595](https://linear.app/yala-pe/issue/YAL-595/prueba-de-interfaz-inestable-limite-de-la-tarjeta-pierde-el-foco-del) | Prueba de interfaz inestable: «Límite de la tarjeta» pierde el foco del teclado | 2026-12-18 |
| [YAL-601](https://linear.app/yala-pe/issue/YAL-601/conciliador-en-una-tarjeta-dos-textos-del-estado-dicen-mes-en-vez-de) | Conciliador en una tarjeta: dos textos del estado dicen «mes» en vez de «ciclo» | 2026-12-18 |
| [YAL-597](https://linear.app/yala-pe/issue/YAL-597/yala-web-gasto-de-grupo-con-reparto-exacto-nativo-en-el-gateway-split) | Yala web: gasto de grupo con reparto exacto nativo en el gateway (split_type ex… | 2026-12-18 |
| [YAL-602](https://linear.app/yala-pe/issue/YAL-602/yala-web-conciliador-de-pdf-con-1-conciliacion-gratis-al-mes-y-pro) | Yala web: conciliador de PDF con 1 conciliación gratis al mes y Pro desde la se… | 2026-12-18 |
| [YAL-596](https://linear.app/yala-pe/issue/YAL-596/yala-web-poner-el-saldo-inicial-al-crear-una-cuenta-ampliar-web6-01) | Yala web: poner el saldo inicial al crear una cuenta (ampliar web6_01) | 2026-12-18 |
| [YAL-564](https://linear.app/yala-pe/issue/YAL-564/yala-web-si-cierras-un-gasto-o-un-pago-mientras-se-envia-y-falla-nadie) | Yala web: si cierras un gasto o un pago mientras se envía y falla, nadie te avi… | 2026-12-18 |
| [YAL-557](https://linear.app/yala-pe/issue/YAL-557/pasar-dinero-a-tu-cuenta-de-ahorros-no-llena-la-meta-iphone-y-web) | Pasar dinero a tu cuenta de ahorros no llena la meta (iPhone y web) | 2026-12-18 |
| [YAL-567](https://linear.app/yala-pe/issue/YAL-567/distribucion-y-los-filtros-de-estadisticas-ignoran-la-necesidad-puesta) | Distribución y los filtros de Estadísticas ignoran la necesidad puesta a mano (… | 2026-12-18 |
| [YAL-607](https://linear.app/yala-pe/issue/YAL-607/revision-de-codigo-con-ia-crear-reviewmd-ampliar-casos-y-arreglar-los) | Revisión de código con IA: crear REVIEW.md, ampliar casos y arreglar los 2 hall… | 2026-12-18 |
| [YAL-609](https://linear.app/yala-pe/issue/YAL-609/revision-del-paywall-de-yala-ios-y-web-y-propuestas-visuales-con) | Revisión del paywall de Yala (iOS y web) y propuestas visuales con referencias… | 2026-12-18 |
| [YAL-598](https://linear.app/yala-pe/issue/YAL-598/cuotas-ios-adelantar-cuotas-pago-parcial-anticipado-migracion-sql) | Cuotas iOS: adelantar cuotas (pago parcial anticipado) + migración SQL | 2026-12-19 |
| [YAL-608](https://linear.app/yala-pe/issue/YAL-608/bandeja-seleccionar-todo-compara-cuantos-hay-elegidos-no-cuales) | Bandeja: «Seleccionar todo» compara cuántos hay elegidos, no cuáles | 2026-12-19 |
| [YAL-606](https://linear.app/yala-pe/issue/YAL-606/cuotas-web-adelantar-cuotas-pago-parcial-anticipado) | Cuotas web: adelantar cuotas (pago parcial anticipado) | 2026-12-19 |
| [YAL-610](https://linear.app/yala-pe/issue/YAL-610/destrabe-de-los-pr-abiertos-de-24-antes-del-barrido-y-la-build-6) | Destrabe de los PR abiertos de 2.4 antes del barrido y la build 6 | 2026-12-19 |
| [YAL-599](https://linear.app/yala-pe/issue/YAL-599/ios-un-cambio-de-hora-o-un-apagado-de-un-aviso-que-llega-de-la-nube-no) | iOS: un cambio de hora o un apagado de un aviso que llega de la nube no reprogr… | 2026-12-19 |
| [YAL-364](https://linear.app/yala-pe/issue/YAL-364/tocar-el-aviso-de-algo-en-la-bandeja-abre-la-bandeja-no-el-registro) | Tocar el aviso de algo en la Bandeja abre la Bandeja, no el registro suelto | 2026-12-19 |
| [YAL-611](https://linear.app/yala-pe/issue/YAL-611/barrido-qa-de-24-antes-de-la-build-6-con-todo-lo-que-entro-desde-la) | Barrido QA de 2.4 antes de la build 6, con todo lo que entró desde la build 5 | 2026-12-19 |
