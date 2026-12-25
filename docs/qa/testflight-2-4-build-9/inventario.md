# TestFlight 2.4 build 9 · inventario

Medido desde el 24-dic-2026 a las 23:35 (Lima), en la Max. Base archivada: el árbol de `origin/2.4` en `aa295aca0`
(merge de #1708) más el número de build, que va en el PR de esta sesión. Esta sesión no
desplegó nada: iCloud, Cloudflare y Supabase, solo lectura.

## Veredicto

**Subida.** Yala 2.4 (9) está en TestFlight para «Test interno», procesada (**VALID**), con Sentry activo, el preflight en OK, la app
y las cuatro extensiones firmadas en 2.4 (9) y las notas de «Qué probar» en es-MX. No se envió a la tienda ni a grupos externos.

**No falta ninguna pieza de la app.**

## Cómo entraron los PR abiertos

- El barrido (`tickets/done/barrido-2-4-tras-los-tres-lotes.md`) dice que la subida puede seguir.
- **#1709** (app y web) entró a las 00:06, con sus pruebas en verde. **#1708** (solo CI) entró a la 01:08: esperó máquina porque la
  nocturna las ocupaba. Ninguno chocó y no hubo que tocar sus ramas.
- **La punta `aa295aca0` está en verde** (corrida 51737122782, segundo intento: en el primero GitHub no dio máquina y no probó nada).
  Al entrar en `2.4` el CI solo compila la app y las pruebas; las unitarias corren en cada PR.
- **Queda abierto #1695**, borrador con material de la tienda de OpenAI: solo documentos, y dice «no mergear» porque falta grabar
  el video. No es de la app.

## Subida

- **Número:** `asc builds next-build-number` → 9. `CURRENT_PROJECT_VERSION` 9 y `MARKETING_VERSION` 2.4 en los 28 bloques.
- **Pruebas sobre el árbol archivado:** las del barrido, que midió la misma suma (`cf0a3d0a9`; la única diferencia son dos
  documentos): 20.571 unitarias sin rojos y 58 de 58 de interfaz. Aquí se compilaron `Yala` en Release y `Yala Dev`. No se
  repitieron pruebas.
- **Archivado:** `asc xcode archive` (Release, `generic/platform=iOS`, `-allowProvisioningUpdates`, DerivedData nuevo), Xcode 27.3.
  **ARCHIVE SUCCEEDED** a las 23:43, a la primera. El cambio de Broadcast Capability en los App IDs no dio problemas de firma.
- **Cuándo:** se archivó con #1709 y #1708 aún en el CI, sumados en local. Se subió solo después de que entraran y de comprobar que
  el árbol de `2.4` es el mismo.
- **Versiones y firma** (`plutil`, `codesign --verify --strict`; la app, también con `--deep`): `Yala.app` y, dentro de `PlugIns/`,
  `YalaNotificacionAprobar`, `YalaNotificacionSinDuplicar`, `YalaShare` y `YalaWidgetsExtension`. Las cinco en 2.4 (9) y firmadas.
- **Preflight** (`bash scripts/asc-preflight.sh` sobre el `.xcarchive`), salida literal:

```
✅ OPENAI_API_KEY ausente del binario.
✅ EXCHANGE_RATE_API_KEY ausente del binario.
✅ SENTRY_DSN presente en el binario.
✅ Sin campos de iCloud pendientes de desplegar.

✅ Pre-flight OK — el build es seguro para subir.
```

- **Sentry:** 5 dSYM subidos y commits asociados a `com.jurgenschmidt.yala@2.4+9`.
- **App Store Connect:** `asc xcode export --wait` → **EXPORT SUCCEEDED**, a la 01:40. Único aviso, el de siempre: los símbolos de
  `Sentry.framework`. Ninguno nuevo.
- **TestFlight:** build `fff93560`, **VALID** a las 01:44; sin cifrado que declarar, `IN_BETA_TESTING`. «Test interno» tiene acceso a
  todas las builds. «Qué probar» comprobado igual a `notas-que-probar.txt`.

## Despliegues, medidos en solo lectura

| Pieza | Cómo | Resultado |
|---|---|---|
| iCloud, Production y Development | `xcrun cktool export-schema`, contenedores `yala` y `yala.dev` | Los cuatro iguales a los `.ckdb` del repo, y Production igual a Development. **Nada que desplegar** |
| `@Model` cambiados | `git diff 43f2da0e3 -- Yala/Models` | Ningún campo nuevo: solo se ajusta la fecha al guardar. `pendingProductionDeploy` vacío |
| Worker del gateway | `GET /config` | Manifiesto 19 y Grupos 5 en producción y staging, igual que el repo. **Qué versión está desplegada no se midió** |
| D1 del gateway | Archivos del repo | `0012_correo_tarjeta_canal.sql` es nueva desde la build 8. **No se midió si está aplicada** |
| Supabase | Archivos del repo | `web8_03_editar_gasto_conserva_cuotas.sql` es nueva desde la build 8. **No se midió si está aplicada** |
| Yala web | El JavaScript que sirve `app.yala-app.pe` | **No trae** el texto «En 12 cuotas» de #1709: falta desplegarla. Staging sirve lo mismo |
| Conector de IA | `GET mcp.yala-app.pe` | Responde 200. **Qué versión está desplegada no se midió** |
| Sitio, `yala-app.pe/pro` | `GET` | 200 |

La sesión de Cloudflare de la Max es de otra cuenta y la de Yala la rechaza (`Authentication error 10000`); tampoco hay CLI ni
sesión de Supabase. No se buscó otra vía.

**Para Dan, no frena la app** (los scripts, antes que el gateway). La web falta seguro; el resto, comprobar primero si ya está:

1. **Yala web y el conector de IA**, de `2.4`. Hasta entonces, con los datos en la cuenta de Yala, enseñan el dato interno de las cuotas
   en «Lo que llegó», y aprobar en la web una compra en cuotas la guarda sin cuotas (#1701, #1709).
2. **`web8_03_editar_gasto_conserva_cuotas.sql`** en Supabase, primero staging. Marcha atrás: `web8_03_rollback.sql` (#1706).
3. **Migración `0012` y el gateway**, primero staging. Hasta entonces no actúan el aviso único cuando el correo llega antes que Apple
   Pay (#1705), el cierre completo de la tarjeta del correo (#1702) ni la edición de repartos desde la web (#1706). En la build 8
   faltaban también #1680 y #1682: comprobar si ya entraron.
4. `LIVEACTIVITY_CORREO_CANAL` sigue en `off` hasta su prueba en el iPhone 14.

## Conocido, no frena

- La mascota flotante puede tapar un importe o un botón al abrir: [YAL-771](https://linear.app/yala-pe/issue/YAL-771). Ya estaba en
  la build 8.
- En portugués con letra grande, el mes se corta al conciliar: [YAL-770](https://linear.app/yala-pe/issue/YAL-770). Ya estaba.
- «Te falta pagar» no lleva «≈» cuando suma un pago de monto variable. Ya está en la 2.3.1 publicada.

## PR con base 2.4 desde la build 8

Desde #1697, el cierre de la build 8. «En la base» = su commit de merge es ancestro de la base archivada.

| PR | Qué es | Estado | Commit de merge | En la base |
|---|---|---|---|---|
| [#1695](https://github.com/jur211296/Yala/pull/1695) | Material del video demo de OpenAI (borrador, documentos) | abierto | — | no |
| [#1697](https://github.com/jur211296/Yala/pull/1697) | Cierre de 2.4: los 15 PR abiertos en uno, y la build 8 | mergeado | `be096d477` | sí |
| [#1698](https://github.com/jur211296/Yala/pull/1698) | Yala 2.4 build 8 en TestFlight: notas, inventario y registro | mergeado | `43f2da0e3` | sí |
| [#1699](https://github.com/jur211296/Yala/pull/1699) | Dos teléfonos sin conexión ya no inflan la deuda del saldo inicial de una tarjeta | mergeado | `6b2065b7d` | sí |
| [#1700](https://github.com/jur211296/Yala/pull/1700) | Comprobación corta por zona antes de cada commit y `SECURITY.md` | mergeado | `a87aef842` | sí |
| [#1701](https://github.com/jur211296/Yala/pull/1701) | Conciliación: intereses juntos, cuotas en la Bandeja, cobros idénticos y «≈» en presupuestos | mergeado | `97c9d862f` | sí |
| [#1702](https://github.com/jur211296/Yala/pull/1702) | Servidor: el cierre de la tarjeta del correo va completo, y base para los canales | mergeado | `c7166faea` | sí |
| [#1703](https://github.com/jur211296/Yala/pull/1703) | Servidor: la tarjeta del correo por canal de difusión, apagada | mergeado | `cd17c215d` | sí |
| [#1704](https://github.com/jur211296/Yala/pull/1704) | CI: un PR pide dos Mac y le basta uno | mergeado | `8e91172ae` | sí |
| [#1705](https://github.com/jur211296/Yala/pull/1705) | Un solo aviso si el correo del banco llega antes que Apple Pay | mergeado | `cc68e4e26` | sí |
| [#1706](https://github.com/jur211296/Yala/pull/1706) | Pagos de grupo unidos a un cargo, repartos editados a la vez y saldo inicial con dos teléfonos | mergeado | `06dd6d618` | sí |
| [#1707](https://github.com/jur211296/Yala/pull/1707) | Destrabe diario del 24-dic (documentos) | mergeado | `b55e116ff` | sí |
| [#1708](https://github.com/jur211296/Yala/pull/1708) | CI: la nocturna en 22 tandas y un solo aviso cuando no hay máquina | mergeado | `aa295aca0` | sí |
| [#1709](https://github.com/jur211296/Yala/pull/1709) | Detalles de la conciliación y la Bandeja, cuotas desde la web y último segundo del día | mergeado | `74cce82f8` | sí |
| [#1710](https://github.com/jur211296/Yala/pull/1710) | Barrido de 2.4 tras los tres lotes (documentos) | mergeado | `ee41509d9` | sí |

## Cards de Yala hechas desde la build 8

| Card | Qué es | Cerrada (UTC) | Dónde está |
|---|---|---|---|
| [YAL-735](https://linear.app/yala-pe/issue/YAL-735) | Cierre de Yala 2.4: recoger PR, dejarla verde y subir a TestFlight | 2026-12-24 | #1697 y #1698 |
| [YAL-741](https://linear.app/yala-pe/issue/YAL-741) | Saldo inicial de tarjeta en cuotas: dos teléfonos sin conexión dejan mal la deu… | 2026-12-24 | #1699 |
| [YAL-737](https://linear.app/yala-pe/issue/YAL-737) | Dar a Yala una comprobación corta por zona y su SECURITY.md | 2026-12-24 | #1700 |
| [YAL-742](https://linear.app/yala-pe/issue/YAL-742) | Lote de conciliación y Bandeja después de TestFlight: intereses juntos, cuotas… | 2026-12-24 | #1701 |
| [YAL-745](https://linear.app/yala-pe/issue/YAL-745) | Destrabe diario 2026-12-23: 15 PR de 2.4 caídos por falta de máquina | 2026-12-24 | Sin código propio |
| [YAL-760](https://linear.app/yala-pe/issue/YAL-760) | Servidor: preparar canales de difusión y retirar la tarjeta del correo al vencer | 2026-12-24 | #1702 |
| [YAL-738](https://linear.app/yala-pe/issue/YAL-738) | Bajar el CI de Yala a menos de 60 minutos de mediana | 2026-12-24 | #1704 |
| [YAL-748](https://linear.app/yala-pe/issue/YAL-748) | Pagos de grupo unidos a un cargo: descartar se salta un mes y su aviso no se va… | 2026-12-25 | #1706 |
| [YAL-767](https://linear.app/yala-pe/issue/YAL-767) | Destrabe diario 2026-12-24: sintaxis de verify en PR #1700 y relanzar PR #1701… | 2026-12-25 | #1707 |
| [YAL-744](https://linear.app/yala-pe/issue/YAL-744) | La nocturna de interfaz ya no cabe en 14 tandas: cada noche se cortan entre 2 y… | 2026-12-25 | #1708 |
| [YAL-743](https://linear.app/yala-pe/issue/YAL-743) | CI: el aviso «la suite no llegó a correr» se manda en cada reintento de un trab… | 2026-12-25 | #1708 |
| [YAL-747](https://linear.app/yala-pe/issue/YAL-747) | Detalles menores del barrido final de 2.4: textos de la conciliación y pantalla… | 2026-12-25 | #1709 |
| [YAL-759](https://linear.app/yala-pe/issue/YAL-759) | Aprobar en Yala web una compra en cuotas de la Bandeja la guarda sin cuotas | 2026-12-25 | #1709 |
| [YAL-765](https://linear.app/yala-pe/issue/YAL-765) | Barrido de Yala 2.4 después de los tres lotes, antes de la nueva subida a TestF… | 2026-12-25 | #1710 |

Con código dentro de esta build y en QA: YAL-661 (aviso único) y YAL-761 (tarjeta por canal, apagada). Las dos esperan el despliegue
del gateway. Siguen en QA desde antes: YAL-678, YAL-637 y YAL-639 (visto bueno visual), y YAL-714, YAL-646, YAL-649 y YAL-654 (piden
un pago real).
