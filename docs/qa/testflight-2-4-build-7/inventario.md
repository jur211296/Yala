# TestFlight 2.4 build 7 · inventario

Medido el 21-dic-2026 desde las 17:30 (Lima), en la Mini. Base archivada: `98205d314` (`origin/2.4`, merge de #1628) más el
commit de versión de esta rama (`9e20ac80f`). Esta sesión no desplegó nada: iCloud, Cloudflare y Supabase, solo lectura.

## Veredicto

**Subida.** Yala 2.4 (7) está en TestFlight para «Test interno», procesada (**VALID**), con Sentry activo, el preflight en
OK, la app y las cuatro extensiones firmadas en 2.4 (7) y las notas de «Qué probar» en es-MX. No se envió a la tienda.

**No falta ninguna pieza de la app:** al archivar no quedaba ningún PR abierto contra 2.4. Lo que falta está en el servidor y
no frena (ver «Despliegues»).

## Subida

- **¿Se podía subir?** El barrido (`tickets/done/barrido-qa-2-4-pre-build7.md`) dice que sí, sin bloqueantes.
- **#1628**, una sola notificación por gasto, seguía en CI al empezar. Entró en verde a las 17:42 y va dentro.
- **Número:** `asc builds next-build-number` → 7. `CURRENT_PROJECT_VERSION` 7 y `MARKETING_VERSION` 2.4 en los 28 bloques.
- **Compilación:** `Yala Dev` y `Yala` (Debug) en verde sobre la base final. Sin pruebas de interfaz: ninguna clase pasa por
  lo tocado. La suite entera corrió hoy en el barrido.
- **Archivado:** `asc xcode archive` (Release, `generic/platform=iOS`, `-allowProvisioningUpdates`, DerivedData nuevo),
  17:52 a 18:03. **ARCHIVE SUCCEEDED**.
- **Versiones y firma** (`plutil`, `codesign --verify --strict`; la app, también con `--deep`): `Yala.app` y, dentro de
  `PlugIns/`, `YalaNotificacionAprobar`, `YalaNotificacionSinDuplicar`, `YalaShare` y `YalaWidgetsExtension`. Las cinco en
  2.4 (7) y firmadas.
- **Preflight** (`bash scripts/asc-preflight.sh` sobre el `.xcarchive`), salida literal:

```
✅ OPENAI_API_KEY ausente del binario.
✅ EXCHANGE_RATE_API_KEY ausente del binario.
✅ SENTRY_DSN presente en el binario.
✅ Sin campos de iCloud pendientes de desplegar.

✅ Pre-flight OK — el build es seguro para subir.
```

- **Sentry:** 5 dSYM subidos y commits asociados a `com.jurgenschmidt.yala@2.4+7`.
- **App Store Connect:** `asc xcode export --wait` → **EXPORT SUCCEEDED**. Único aviso, el de siempre: los símbolos de
  `Sentry.framework`. Ninguno nuevo.
- **TestFlight:** build `2257bac5`, subida a las 18:07 y **VALID** antes de las 18:10; cifrado `exempt`, `IN_BETA_TESTING`.
  «Test interno» tiene acceso a todas las builds: no admite asignación a mano. «Qué probar» en es-MX, comprobado igual a
  `notas-que-probar.txt`.

## Despliegues, medidos en solo lectura

| Pieza | Cómo | Resultado |
|---|---|---|
| iCloud, Production y Development | `xcrun cktool export-schema`, contenedores `yala` y `yala.dev` | Los cuatro iguales entre sí y a los `.ckdb` de Production del repo. **Nada que desplegar** |
| `@Model` cambiados | `git diff ef272fe93 98205d314 -- Yala/Models` | Ninguno. `pendingProductionDeploy` vacío; la paridad de esquema corrió en verde en la suite del barrido |
| Worker del gateway, versión | `GET /config` y `wrangler deployments list` | En producción y staging, la versión del **18-dic 13:40 UTC**, con `manifestVersion` **18** y `groupsManifestVersion` 5. El repo va en 19 y 5. **Falta desplegar todo lo del servidor desde la build 6** |
| Worker, banderas de las tarjetas | `wrangler versions view` | `LIVEACTIVITY_CORREO` **on** y `LIVEACTIVITY_PUSH` **off** en los dos entornos, igual que `wrangler.toml`. Las notas de la build 6 decían que la del correo estaba apagada; hoy está encendida |
| D1 del gateway | `wrangler d1 migrations list --remote` | Pendiente solo `0011_conciliador_web_uso.sql`, en los dos entornos. Es del Worker de la web. `0010`, la de la tarjeta del correo, está aplicada |
| Supabase, lo que usa la app | `information_schema.columns` en producción y staging | Falta `tx_items.installment_prepaid_count` (`web8_02_cuotas_adelanto.sql`) en los dos. Sin SQL nuevo desde la build 6. La app no la manda hasta que el servidor anuncie el manifiesto 19: **no frena** |
| Supabase, lo que usa la web | `pg_proc` en producción | Están las funciones de escritura directa, favoritos, grupos, preferencias, avisos y alta. No está `web_adelantar_cuotas` |
| Sitio, enlace de Yala Pro | `GET https://yala-app.pe/pro` | **404:** la página sale con el despliegue del sitio. Hasta entonces el enlace no abre la app |

**Para Dan, no frena la app, en este orden:**

1. `web8_02_cuotas_adelanto.sql` en Supabase, staging y luego producción. Sin eso, el Worker 19 daría 502 al verificar.
2. El Worker del gateway con el manifiesto 19. Trae los arreglos de las tarjetas: cerrar la del correo a los 5 minutos,
   juntar Apple Pay y correo, una sola notificación y el silencio de noche (#1612, #1623, #1624, #1627, #1628, #1630, #1631,
   #1632, #1634 y #1635).
3. D1 `0011` y la web. El sitio, con la página `/pro`, sale desde `1.0`.

## Conocido, no frena

- Hasta el paso 2 de arriba, un gasto que llega por Apple Pay y por correo puede dar dos avisos, la tarjeta del correo puede
  tardar en irse y de noche su aviso suena.
- Una cuota adelantada no viaja por Modo Nube a la web ni a otros dispositivos (paso 1 y 2).
- Con el servidor al día, de noche el aviso único de Apple Pay y correo sonará: [YAL-666](https://linear.app/yala-pe/issue/YAL-666).
- Dividir boleta: el pie de «Porciones» trunca un céntimo («6.85» cuando tocan 6.86) y, en inglés con texto muy grande, el
  «%» cae solo: [YAL-667](https://linear.app/yala-pe/issue/YAL-667).

## PR con base 2.4 desde la build 6

Desde #1601: los numerados tras el PR de la build 6 (#1600). «En la base» = el commit de merge es ancestro de `98205d314`.
#1601 y #1602 entraron antes que #1600, pero después de archivar la build 6: también son nuevos en esta.

| PR | Qué es | Estado | Commit de merge | En la base |
|---|---|---|---|---|
| [#1601](https://github.com/jur211296/Yala/pull/1601) | Lote nocturno 2.4: pruebas rápidas con módulo vacío, cuarentena vencida y saldo inicial en cuotas | mergeado | `f1c5244f6` | sí |
| [#1602](https://github.com/jur211296/Yala/pull/1602) | docs(mascota): revisión profunda de la Gota con Fable y Mobbin (propuestas A/B/C) | mergeado | `aeee9460c` | sí |
| [#1603](https://github.com/jur211296/Yala/pull/1603) | fix(bandeja): un gasto compartido ya repartido no vuelve a Pendientes | mergeado | `f74e9f923` | sí |
| [#1604](https://github.com/jur211296/Yala/pull/1604) | Mascota 1/4: la Gota que habla y la Gota viva sentada sobre el «+» | mergeado | `0ea2d71c4` | sí |
| [#1605](https://github.com/jur211296/Yala/pull/1605) | Mascota 2/4: vuelven los «?» y la Gota explica dentro de la ayuda | mergeado | `a18e675f2` | sí |
| [#1606](https://github.com/jur211296/Yala/pull/1606) | feat(mascota): las salidas de IA las dice la Gota y el chat se presenta y firma | mergeado | `6e5f01ceb` | sí |
| [#1607](https://github.com/jur211296/Yala/pull/1607) | fix(2.4): planificados con inicio futuro, ×100 al editar saldo y borradores, curva de ventas en cuotas | mergeado | `30b3e9e59` | sí |
| [#1608](https://github.com/jur211296/Yala/pull/1608) | feat(mascota): la Gota habla en cada pestaña | mergeado | `a8618703d` | sí |
| [#1609](https://github.com/jur211296/Yala/pull/1609) | Plugin de Claude a producción y postulación al directorio, lista para enviar | mergeado | `c668dc987` | sí |
| [#1610](https://github.com/jur211296/Yala/pull/1610) | docs(live-activities): auditoría de tarjetas y notificaciones de gastos | mergeado | `596d0ecd8` | sí |
| [#1611](https://github.com/jur211296/Yala/pull/1611) | feat(mcp): paquete del plugin de ChatGPT y material de postulación a su tienda | mergeado | `6fccfe0ae` | sí |
| [#1612](https://github.com/jur211296/Yala/pull/1612) | Gateway: el reloj de cierre no cuenta como cerrada una tarjeta del correo sin permiso de cierre | mergeado | `b5e5878b3` | sí |
| [#1613](https://github.com/jur211296/Yala/pull/1613) | Live Activities: guardar y reintentar el permiso de cierre de la tarjeta del correo | mergeado | `00536577a` | sí |
| [#1614](https://github.com/jur211296/Yala/pull/1614) | Live Activity de Apple Pay: «Guardar» busca repetidos antes de guardar | mergeado | `9a22ac828` | sí |
| [#1615](https://github.com/jur211296/Yala/pull/1615) | fix(gateway): LIVEACTIVITY_CORREO en «on» en wrangler.toml, como está desplegado | mergeado | `10d0870be` | sí |
| [#1616](https://github.com/jur211296/Yala/pull/1616) | Bandeja: aprobar, descartar o borrar un gasto cierra sus Live Activities | mergeado | `d4bc896a5` | sí |
| [#1617](https://github.com/jur211296/Yala/pull/1617) | docs(boleta): propuesta y maquetas del rediseño de dividir la boleta | mergeado | `16267ba5b` | sí |
| [#1618](https://github.com/jur211296/Yala/pull/1618) | fix(live-activities): tocar una tarjeta gemela cierra también la otra | mergeado | `1e20b8a4c` | sí |
| [#1619](https://github.com/jur211296/Yala/pull/1619) | feat(primeros-pasos): «Tu Yala está listo» y «Hoy pagas S/ 0.00» en la oferta del final | mergeado | `00306eaa3` | sí |
| [#1620](https://github.com/jur211296/Yala/pull/1620) | Paywall iOS: «Hoy pagas S/ 0.00», vitrina con Yala IA y línea de tiempo en orden | mergeado | `5eb431ebc` | sí |
| [#1621](https://github.com/jur211296/Yala/pull/1621) | Candados Pro de la web llevan al iPhone con QR o botón, y enlace universal /pro | mergeado | `01a538424` | sí |
| [#1622](https://github.com/jur211296/Yala/pull/1622) | fix: lote nocturno 2.4 — cerrar sesión cierra Yala web, partículas del splash, expulsión de grupos y borrado de metas | mergeado | `8a2d4033d` | sí |
| [#1623](https://github.com/jur211296/Yala/pull/1623) | fix(gateway): el permiso de cierre de la tarjeta del correo acepta solo la sesión | mergeado | `87a29138e` | sí |
| [#1624](https://github.com/jur211296/Yala/pull/1624) | Gateway: permiso de inicio y registro de Apple Pay aceptan solo la sesión | mergeado | `457c23811` | sí |
| [#1625](https://github.com/jur211296/Yala/pull/1625) | fix(live-activities): Apple Pay completa la tarjeta del correo del mismo gasto | mergeado | `53c244dc3` | sí |
| [#1626](https://github.com/jur211296/Yala/pull/1626) | fix(bandeja): «Es el mismo» cierra las Live Activities de los dos gastos | mergeado | `22aa6a90e` | sí |
| [#1627](https://github.com/jur211296/Yala/pull/1627) | fix(gateway): el correo completa la tarjeta de Apple Pay en vez de abrir otra | mergeado | `8b828a657` | sí |
| [#1628](https://github.com/jur211296/Yala/pull/1628) | Una sola notificación por gasto con Apple Pay y correo | mergeado | `98205d314` | sí |
| [#1629](https://github.com/jur211296/Yala/pull/1629) | feat(live-activities): cuenta regresiva «Se va en…» y texto de la tarjeta unida | mergeado | `34cf3c80a` | sí |
| [#1630](https://github.com/jur211296/Yala/pull/1630) | Servidor: usar la tarjeta del correo en un aparato la cierra en los demás | mergeado | `848d12710` | sí |
| [#1631](https://github.com/jur211296/Yala/pull/1631) | Servidor: si el registro de Apple Pay llega después, retira su tarjeta repetida | mergeado | `836c6565e` | sí |
| [#1632](https://github.com/jur211296/Yala/pull/1632) | Servidor: dos compras reales iguales por correo en 10 min avisan las dos | mergeado | `1aa27ed30` | sí |
| [#1633](https://github.com/jur211296/Yala/pull/1633) | docs(liveactivity): canales de difusión de iOS 18 para la tarjeta del correo, medir y preparar | mergeado | `65726515e` | sí |
| [#1634](https://github.com/jur211296/Yala/pull/1634) | Servidor: dos pagos iguales con sus correos se unen uno a uno | mergeado | `31d647f19` | sí |
| [#1635](https://github.com/jur211296/Yala/pull/1635) | De noche, la tarjeta del correo no se abre y el aviso sale sin sonar | mergeado | `8ba0debf9` | sí |
| [#1636](https://github.com/jur211296/Yala/pull/1636) | Conector: acceso de revisor con correo y contraseña solo para la lista de revisores | mergeado | `b7a234130` | sí |
| [#1637](https://github.com/jur211296/Yala/pull/1637) | Boleta: hoja de la línea con selector de personas y reparto flexible | mergeado | `b9e964205` | sí |
| [#1638](https://github.com/jur211296/Yala/pull/1638) | Boleta: imagen compartida detallada, bien escrita y sin los dos fallos | mergeado | `b06acb8c6` | sí |
| [#1639](https://github.com/jur211296/Yala/pull/1639) | La píldora compacta del Live Activity ya no se recorta | mergeado | `7b8ace246` | sí |
| [#1640](https://github.com/jur211296/Yala/pull/1640) | Barrido QA de 2.4 antes de la build 7: puede subir | mergeado | `48a594f3f` | sí |

## Cards de Yala hechas desde la build 6

| Card | Qué es | Cerrada (UTC) |
|---|---|---|
| [YAL-619](https://linear.app/yala-pe/issue/YAL-619) | Gasto compartido ya repartido vuelve a aparecer en Bandeja de Entrada | 2026-12-19 |
| [YAL-620](https://linear.app/yala-pe/issue/YAL-620) | Mascota pieza 1/4: la Gota que habla (56 pt, globo con cola) y la Gota viva sen… | 2026-12-19 |
| [YAL-621](https://linear.app/yala-pe/issue/YAL-621) | Mascota 2/4: vuelven los «?» y la Gota explica dentro de la ayuda | 2026-12-19 |
| [YAL-622](https://linear.app/yala-pe/issue/YAL-622) | Mascota 3/4: salidas de IA con la Gota y chat que se presenta y firma | 2026-12-20 |
| [YAL-401](https://linear.app/yala-pe/issue/YAL-401) | Planificados: un pago que empieza el mes que viene sale hoy como «Vence hoy» si… | 2026-12-20 |
| [YAL-381](https://linear.app/yala-pe/issue/YAL-381) | Saldo inicial al editar una cuenta: posible ×100 con punto de miles | 2026-12-20 |
| [YAL-382](https://linear.app/yala-pe/issue/YAL-382) | Monto de un borrador al abrir Nuevo registro: posible ×100 con punto de miles | 2026-12-20 |
| [YAL-132](https://linear.app/yala-pe/issue/YAL-132) | La curva proyectada toma una venta en cuotas como ingreso mensual fijo | 2026-12-20 |
| [YAL-623](https://linear.app/yala-pe/issue/YAL-623) | Mascota 4/4: la Gota habla en cada pestaña | 2026-12-20 |
| [YAL-633](https://linear.app/yala-pe/issue/YAL-633) | Gateway: el reloj de cierre no cuenta como cerrada una tarjeta del correo sin p… | 2026-12-20 |
| [YAL-634](https://linear.app/yala-pe/issue/YAL-634) | App: guardar y reintentar el permiso de cierre de la tarjeta del correo que no… | 2026-12-20 |
| [YAL-630](https://linear.app/yala-pe/issue/YAL-630) | Live Activity de Apple Pay: «Guardar» comprueba repetidos antes de guardar (P1) | 2026-12-20 |
| [YAL-629](https://linear.app/yala-pe/issue/YAL-629) | wrangler.toml dice LIVEACTIVITY_CORREO off y producción la tiene encendida | 2026-12-20 |
| [YAL-638](https://linear.app/yala-pe/issue/YAL-638) | Web y enlace universal: candados Pro llevan al iPhone con QR o botón | 2026-12-21 |
| [YAL-518](https://linear.app/yala-pe/issue/YAL-518) | A veces las partículas de la pantalla de inicio siguen animándose con Yala ya a… | 2026-12-21 |
| [YAL-119](https://linear.app/yala-pe/issue/YAL-119) | Si te expulsan de un grupo y vuelves, el arranque decide con la fila equivocada | 2026-12-21 |
| [YAL-131](https://linear.app/yala-pe/issue/YAL-131) | Metas en la nube: subir también lo borrado antes de actualizar el servidor | 2026-12-21 |
| [YAL-636](https://linear.app/yala-pe/issue/YAL-636) | Propuesta rediseño división de boleta: selector, reparto e imagen compartida | 2026-12-21 |
| [YAL-643](https://linear.app/yala-pe/issue/YAL-643) | Gateway: el permiso de cierre de la tarjeta del correo acepta solo la sesión | 2026-12-21 |
| [YAL-644](https://linear.app/yala-pe/issue/YAL-644) | Gateway: permiso de inicio y registro de Apple Pay aceptan solo la sesión | 2026-12-21 |
| [YAL-626](https://linear.app/yala-pe/issue/YAL-626) | Preparar postulación de Yala al directorio de conectores de Claude | 2026-12-21 |
| [YAL-635](https://linear.app/yala-pe/issue/YAL-635) | Bandeja: «son el mismo» cierra las Live Activities de los dos gastos | 2026-12-21 |
| [YAL-647](https://linear.app/yala-pe/issue/YAL-647) | Servidor: el correo completa la tarjeta de Apple Pay en vez de abrir otra | 2026-12-21 |
| [YAL-650](https://linear.app/yala-pe/issue/YAL-650) | Tarjetas de gasto: cuenta regresiva «Se va en…» y texto de la tarjeta unida | 2026-12-21 |
| [YAL-651](https://linear.app/yala-pe/issue/YAL-651) | Servidor: usar la tarjeta del correo en un aparato la cierra en los demás | 2026-12-21 |
| [YAL-648](https://linear.app/yala-pe/issue/YAL-648) | Servidor: si el registro de Apple Pay llega después, retira su tarjeta repetida | 2026-12-21 |
| [YAL-653](https://linear.app/yala-pe/issue/YAL-653) | Servidor: dos compras reales iguales por correo en 10 minutos avisan las dos | 2026-12-21 |
| [YAL-645](https://linear.app/yala-pe/issue/YAL-645) | Canales de difusión de iOS 18 para la tarjeta del correo: medir y preparar | 2026-12-21 |
| [YAL-652](https://linear.app/yala-pe/issue/YAL-652) | Servidor: dos pagos iguales con sus correos se unen uno a uno | 2026-12-21 |
| [YAL-657](https://linear.app/yala-pe/issue/YAL-657) | Conector: acceso de revisor con correo y contraseña solo para revisores | 2026-12-21 |
| [YAL-656](https://linear.app/yala-pe/issue/YAL-656) | Boleta: imagen compartida detallada, bien escrita y sin los dos fallos | 2026-12-21 |
| [YAL-665](https://linear.app/yala-pe/issue/YAL-665) | Arreglar la píldora compacta del Live Activity para que no se recorte | 2026-12-21 |
| [YAL-655](https://linear.app/yala-pe/issue/YAL-655) | Boleta: hoja de la línea con selector de personas y reparto flexible | 2026-12-21 |
| [YAL-632](https://linear.app/yala-pe/issue/YAL-632) | Live Activities gemelas: tocar «Aprobar en Yala» en una cierra también la otra… | 2026-12-21 |
| [YAL-631](https://linear.app/yala-pe/issue/YAL-631) | Bandeja: aprobar, descartar o «son el mismo» cierra las Live Activities de ese… | 2026-12-21 |
| [YAL-32](https://linear.app/yala-pe/issue/YAL-32) | Cerrar sesión en el iPhone también cierra las sesiones de Yala web | 2026-12-21 |
| [YAL-663](https://linear.app/yala-pe/issue/YAL-663) | Barrido QA de 2.4 antes de la build 7, con todo lo que entró desde la build 6 | 2026-12-21 |

Siguen en QA con su código dentro de esta build: YAL-637 y YAL-639 (visto bueno visual), YAL-646, YAL-649 y YAL-654 (piden el servidor desplegado y un pago real). El resto, en el barrido.
