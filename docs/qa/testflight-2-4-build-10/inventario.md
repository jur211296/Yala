# TestFlight 2.4 build 10 · inventario

Medido el 28-dic-2026 desde las 11:45 (Lima), en la Max. Base archivada: `origin/2.4` en `e2383ec45` (merge de #1745) más el
número de build, que va en el PR de esta sesión. Esta sesión no desplegó nada: iCloud y el servidor, solo lectura.

## Veredicto

**Subida.** Yala 2.4 (10) está en TestFlight para «Test interno», procesada (**VALID**), con Sentry activo, el preflight en OK, la app
y las cuatro extensiones firmadas en 2.4 (10) y las notas de «Qué probar» en es-MX. No se envió a la tienda ni a grupos externos.

**No falta ninguna pieza en producción que la app necesite.**

## Cómo entraron los PR abiertos

- El barrido (`tickets/done/2026-12-27-barrido-qa-2-4-tras-cola-27-dic.md`) dice que la subida puede seguir.
- **La punta `e2383ec45` está en verde** (corrida 52339834829). Solo trae documentos sobre `702aad070`, así que ahí el CI salta la
  compilación; la de `702aad070`, el último cambio de la app, también está en verde (corrida 52330550076).
- **#1744** (guías web) entró solo a las 11:52, durante el archivado. Respecto a la base archivada solo cambia `Web/`, documentos y una
  prueba: **la app de `2.4` es la archivada**. Por eso no se volvió a archivar.
- **#1695**, borrador con material de la tienda de OpenAI: solo documentos. No se tocó.
- **YAL-794, la tarjeta de tipo de cambio con «X», no va en esta build.** Se encoló el mismo 28-dic, después de esta cola, y el
  barrido no la midió. Va en la siguiente, cuando su PR esté en `2.4`.

## Subida

- **Número:** `asc builds next-build-number` → 10. `CURRENT_PROJECT_VERSION` 10 y `MARKETING_VERSION` 2.4 en los 28 bloques.
- **Pruebas sobre el código archivado:** las del barrido, el mismo día: 20.847 unitarias sin rojos y 33 de 33 de interfaz. El barrido
  dejó medido que la app de `702aad070` es la que probó. No se repitieron.
- **Archivado:** `asc xcode archive` (Release, `generic/platform=iOS`, `-allowProvisioningUpdates`, DerivedData nuevo), Xcode 27.3.
  **ARCHIVE SUCCEEDED** a las 11:54, a la primera. `Yala Dev` también compila.
- **Versiones y firma** (`plutil`, `codesign --verify --strict`; la app, también con `--deep`): `Yala.app` y, dentro de `PlugIns/`,
  `YalaNotificacionAprobar`, `YalaNotificacionSinDuplicar`, `YalaShare` y `YalaWidgetsExtension`. Las cinco en 2.4 (10) y firmadas.
- **Preflight** (`bash scripts/asc-preflight.sh` sobre el `.xcarchive`), salida literal:

```
✅ OPENAI_API_KEY ausente del binario.
✅ EXCHANGE_RATE_API_KEY ausente del binario.
✅ SENTRY_DSN presente en el binario.
✅ Sin campos de iCloud pendientes de desplegar.

✅ Pre-flight OK — el build es seguro para subir.
```

- **Sentry:** 5 dSYM subidos y commits asociados a `com.jurgenschmidt.yala@2.4+10`. Son los 20 últimos: no encontró el de la release
  anterior.
- **App Store Connect:** `asc xcode export --wait` → **EXPORT SUCCEEDED**, a las 11:56. Único aviso, el de siempre: los símbolos de
  `Sentry.framework`.
- **TestFlight:** build `fbf099ff`, **VALID** a las 12:00, `IN_BETA_TESTING`. «Test interno» tiene acceso a todas las builds. «Qué probar»
  comprobado igual a `notas-que-probar.txt`.

## Despliegues, medidos en solo lectura

| Pieza | Cómo | Resultado |
|---|---|---|
| iCloud, Production y Development | `xcrun cktool export-schema`, contenedores `yala` y `yala.dev` | Los cuatro iguales a los `.ckdb` del repo, y Production igual a Development. **Nada que desplegar** |
| `@Model` cambiados | `git diff aa295aca0 e2383ec45 -- Yala/Models` | Ningún campo nuevo: `nonisolated` y una función partida en dos. `pendingProductionDeploy` vacío |
| Gateway | `GET /config` | Manifiesto 19 y Grupos 5 en los dos entornos. Ya sirve `pro.campaigns`, vacía: **#1735 está desplegado**. Que lleve también #1731, que entró antes, es deducción |
| D1 y Supabase | `git diff --name-status aa295aca0 e2383ec45 -- gateway qa/cloud` | Ninguna migración nueva desde la build 9. **Qué está aplicado no se midió** |
| Sitio, `yala-app.pe` | `GET` | `/pro` y `/guias` responden 200. **`/guias/avisos-de-apps/` y `/guias/correos/` dan 404** |
| Yala web y conector de IA | `GET` | Responden 200. **Qué versión está desplegada no se midió** |

**Para Dan, no frena la app:**

1. **El sitio (`Web/`), junto con la salida de la 2.4 y no antes** (#1718, #1744). Con la 2.3.1 publicada, las guías nuevas mandarían a
   pantallas que no tiene. Hasta entonces, «¿Tienes problemas?» de la 2.4 abre un 404 en Avisos de apps y Correos.
2. **El conector de IA (`mcp/`)**, para que lo apuntado en Yala web diga «Yala web» (#1727, #1729).
3. **Gateway:** comprobar que lo desplegado incluye `LIVEACTIVITY_CORREO_CANAL = "on"` en producción (#1731).
4. **Ofertas de Pro:** faltan la llave de compras de App Store Connect y la primera campaña. Sin ellas no sale ninguna oferta (#1739).

## Conocido, no frena

- iPhone SE, inglés, texto XXL: se corta el nombre de la cifra de Estadísticas. [YAL-796](https://linear.app/yala-pe/issue/YAL-796),
  nuevo en esta build.
- iPhone SE: se corta el importe de «Saldo» en Tendencias del Panel. [YAL-797](https://linear.app/yala-pe/issue/YAL-797). Ya estaba en la 9.
- Pasar dólares a soles puede ocultar la tarjeta de tipo de cambio. [YAL-794](https://linear.app/yala-pe/issue/YAL-794), en curso.

## PR con base 2.4 desde la build 9

Desde #1711, el cierre de la build 9. «En la base» = su commit de merge es ancestro de la base archivada.

| PR | Qué es | Estado | Commit de merge | En la base |
|---|---|---|---|---|
| [#1695](https://github.com/jur211296/Yala/pull/1695) | Material del video demo de OpenAI (borrador, documentos) | abierto | — | no |
| [#1711](https://github.com/jur211296/Yala/pull/1711) | Yala 2.4 build 9 en TestFlight: versión, notas e inventario | mergeado | `65446bf3d` | sí |
| [#1712](https://github.com/jur211296/Yala/pull/1712) | Propuesta de posiciones para la mascota (documentos) | mergeado | `ef3d4398a` | sí |
| [#1713](https://github.com/jur211296/Yala/pull/1713) | Semana 11 de redes (documentos) | mergeado | `8b79550e6` | sí |
| [#1714](https://github.com/jur211296/Yala/pull/1714) | «≈» en pagos variables, conciliación con letra grande y comercios del PDF | mergeado | `5f67e5dd0` | sí |
| [#1715](https://github.com/jur211296/Yala/pull/1715) | «Separar» con la fecha exacta, acciones del aviso de préstamo y «≈» en widgets | mergeado | `31eb8e0d0` | sí |
| [#1716](https://github.com/jur211296/Yala/pull/1716) | Pruebas: unitarias más rápidas y nocturna con el simulador aligerado | mergeado | `f9528098a` | sí |
| [#1717](https://github.com/jur211296/Yala/pull/1717) | Importar miles de filas sin parar la pantalla | mergeado | `3c7561cc2` | sí |
| [#1718](https://github.com/jur211296/Yala/pull/1718) | Guías de la web renombradas y con QR que abre la guía en el iPhone | mergeado | `6f2eac49d` | sí |
| [#1719](https://github.com/jur211296/Yala/pull/1719) | Guardar en una cuenta con 20.000 movimientos no congela la app | mergeado | `a66572662` | sí |
| [#1720](https://github.com/jur211296/Yala/pull/1720) | Maquetas de ofertas de Yala Pro (documentos) | mergeado | `6c63b3b8e` | sí |
| [#1721](https://github.com/jur211296/Yala/pull/1721) | Propuestas de animaciones (documentos) | mergeado | `12efa7b38` | sí |
| [#1722](https://github.com/jur211296/Yala/pull/1722) | Propuestas del mes de pago a pago (documentos) | mergeado | `f364fb36d` | sí |
| [#1723](https://github.com/jur211296/Yala/pull/1723) | QA de la tarjeta del correo por canal (documentos) | mergeado | `f74b35fbe` | sí |
| [#1724](https://github.com/jur211296/Yala/pull/1724) | Propuestas de la cifra grande (documentos) | mergeado | `9056a7d4e` | sí |
| [#1725](https://github.com/jur211296/Yala/pull/1725) | Destrabe diario del 25-dic (documentos) | mergeado | `83596e3f4` | sí |
| [#1726](https://github.com/jur211296/Yala/pull/1726) | QA de la tarjeta del correo: corrige el resultado (documentos) | mergeado | `aed8d9241` | sí |
| [#1727](https://github.com/jur211296/Yala/pull/1727) | Detalle con texto grande, tarjeta de dictado huérfana y «Yala web» en el conector | mergeado | `4957abc00` | sí |
| [#1728](https://github.com/jur211296/Yala/pull/1728) | QA de la tarjeta del correo: pasa en el iPhone 14 (documentos) | mergeado | `a1ebb1d3b` | sí |
| [#1729](https://github.com/jur211296/Yala/pull/1729) | El Panel no dice «sin datos» al abrir y «≈» que faltaban | mergeado | `0efbf9762` | sí |
| [#1730](https://github.com/jur211296/Yala/pull/1730) | Pruebas inestables y comprobador de QA | mergeado | `dc8b9f986` | sí |
| [#1731](https://github.com/jur211296/Yala/pull/1731) | Servidor: retirada por canal de la tarjeta del correo, encendida | mergeado | `ea0abc15b` | sí |
| [#1732](https://github.com/jur211296/Yala/pull/1732) | Esconder la mascota en el borde derecho | mergeado | `f37f5c78c` | sí |
| [#1733](https://github.com/jur211296/Yala/pull/1733) | Guardado más ágil, importación segura y pérdida por tipo de cambio | mergeado | `79fc808d4` | sí |
| [#1734](https://github.com/jur211296/Yala/pull/1734) | La cifra grande se elige una vez para toda la app | mergeado | `5f104247b` | sí |
| [#1735](https://github.com/jur211296/Yala/pull/1735) | Servidor: firma y campañas de ofertas de Yala Pro | mergeado | `fe28810ac` | sí |
| [#1736](https://github.com/jur211296/Yala/pull/1736) | «Mi mes» en Panel, Estadísticas y Registros | mergeado | `da0460820` | sí |
| [#1737](https://github.com/jur211296/Yala/pull/1737) | «≈» en Pagos y Tendencias, y aviso de notificaciones en silencio | mergeado | `702aad070` | sí |
| [#1738](https://github.com/jur211296/Yala/pull/1738) | Pruebas y revisiones internas | mergeado | `85132ee8e` | sí |
| [#1739](https://github.com/jur211296/Yala/pull/1739) | Ofertas de Yala Pro y «¿Tienes un código?» | mergeado | `b070aadbc` | sí |
| [#1740](https://github.com/jur211296/Yala/pull/1740) | «Mi mes» en Presupuestos, avisos de Estadísticas e Informes | mergeado | `ce77a8b69` | sí |
| [#1741](https://github.com/jur211296/Yala/pull/1741) | Animaciones: el Panel en cascada, cifras que ruedan y píldora | mergeado | `3427a245c` | sí |
| [#1742](https://github.com/jur211296/Yala/pull/1742) | Animaciones: el gasto vuela a su fila, el presupuesto se expande y el «+» salta | mergeado | `26a6253a7` | sí |
| [#1743](https://github.com/jur211296/Yala/pull/1743) | Panel con texto grande, cero sin signo y saldo inicial que reconsulta | mergeado | `8a928312d` | sí |
| [#1744](https://github.com/jur211296/Yala/pull/1744) | Las seis guías web al día con la 2.4 | mergeado | `da6a98777` | no; no cambia la app |
| [#1745](https://github.com/jur211296/Yala/pull/1745) | Barrido de 2.4 tras la cola del 27-dic (documentos) | mergeado | `e2383ec45` | sí |
