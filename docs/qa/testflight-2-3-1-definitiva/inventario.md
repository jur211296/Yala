# TestFlight definitivo de 2.3.1 — inventario

Medido el 7-dic-2026 de 18:56 a 19:25 (Lima), en la Mini, sobre `origin/2.3.1` en `54cd61954` (merge del PR del aviso
del banco). Todo en solo lectura: esta sesión no desplegó nada.

## Veredicto

**Se sube Yala 2.3.1 (5)**, archivada sobre `54cd61954`. Todo 2.3.1 está dentro.

- **Barrido final** (`docs/qa/barrido-2-3-1-final/informe.md`): «La subida final puede seguir: sí». Tres hallazgos de
  gravedad media o baja, anteriores a 2.3.1 o mejores que antes; ninguno frena.
- **Número:** `asc builds next-build-number --app 6758253109 --version 2.3.1 --platform IOS` → 5 (última procesada y
  subida: 4). `MARKETING_VERSION` 2.3.1 y `CURRENT_PROJECT_VERSION` 5 en los 24 bloques.
- **Archivado y preflight:** `asc xcode archive` (firma automática con `-allowProvisioningUpdates`) y
  `scripts/asc-preflight.sh` → OK. App y tres extensiones en 2.3.1 (5) según `plutil`; `YalaNotificacionSinDuplicar.appex`
  dentro de `PlugIns/` y firmada (`codesign --verify --deep --strict`).
- **Sentry:** el post-action del archivado subió los 4 dSYM y asoció los commits a `com.jurgenschmidt.yala@2.3.1+5`;
  la pasada a mano confirmó «all files are on the server».
- **App Store Connect:** subida a las 19:37; `asc builds uploads list` → `COMPLETE` sin errores ni avisos, y
  `asc builds list` → `VALID`. Pruebas internas `IN_BETA_TESTING`. El grupo «Test interno» recibe todas las builds y
  tiene los 2 testers de la build 4. «Qué probar» cargado en es-MX desde `notas-que-probar.txt`.

## Despliegues, medidos

| Pieza | Cómo | Resultado |
|---|---|---|
| iCloud Producción, `iCloud.com.jurgenschmidt.yala` | `xcrun cktool export-schema --environment production` | idéntico a `Cloudkit Schemas/yala-production.ckdb` |
| iCloud Producción, `iCloud.com.jurgenschmidt.yala.dev` | igual | idéntico a `Cloudkit Schemas/yala_dev-production.ckdb` |
| Paridad del modelo | `PersonalCloudKitSchemaParityTests` en el simulador | 7 de 7; `pendingProductionDeploy` vacío; ningún `@Model` cambió desde la build 4 |
| Supabase producción, g37_01 (`split_groups.is_person`) | `qa/cloud/g37_01-remote.sh production state` | `boolean/NO/false`, reader con la columna |
| Supabase producción, g40_01 (`inbox_drafts.chosen_group_id`) | `qa/cloud/g40_01-remote.sh production state` | existe, `text`, nullable |
| Supabase producción, g41_01 (`scheduled_payments.brand_logo_id`) | `qa/cloud/g41_01-remote.sh production state` | existe, `text`, nullable |
| Migraciones nuevas desde la build 4 | `git diff c2f11d70c origin/2.3.1` (`*.sql`, `gateway/`, manifests) | ninguna |
| Worker del gateway, producción y staging | `/config` | `manifestVersion` 14 y `groupsManifestVersion` 4, igual que `capability_manifest.json` (14) y `group_capability_manifest.json` (4) |

El runbook (`docs/RUNBOOK-staging-ddl.md`) aún marca g40_01 y g41_01 como «PENDIENTE» y g37_01 como «producción
PENDIENTE»: lo medido dice que las tres están aplicadas en producción. El rótulo está viejo; no se tocó (fuera de `toca:`).

## PR con base 2.3.1 desde la build 4

| PR | Estado | Dentro de `origin/2.3.1` | Título |
|---|---|---|---|
| [#1361](https://github.com/jur211296/Yala/pull/1361) | merged | sí | Yala 2.3.1 (4) en TestFlight con el logo del catálogo y Flujo de caja |
| [#1362](https://github.com/jur211296/Yala/pull/1362) | merged | sí | Fallas visibles de 2.3.1: la puerta de Grupos ya no gira sin salida y «Tu salud financiera» se lee con texto grande |
| [#1363](https://github.com/jur211296/Yala/pull/1363) | merged | sí | Pruebas de interfaz en rojo en 2.3.1: verdes o en la cuarentena con su porqué |
| [#1364](https://github.com/jur211296/Yala/pull/1364) | merged | sí | Verificación del logo del catálogo en Modo Nube con la build 4 de 2.3.1 |
| [#1365](https://github.com/jur211296/Yala/pull/1365) | merged | sí | Pruebas inestables del CI de 2.3.1: esperan a una condición, y el selector del gate es reproducible |
| [#1366](https://github.com/jur211296/Yala/pull/1366) | merged | sí | CI de 2.3.1: relanzar los jobs que GitHub no asigna y un ticket en una sola carpeta |
| [#1367](https://github.com/jur211296/Yala/pull/1367) | merged | sí | Web y textos de 2.3.1: ayuda en tema claro verificada, histórico de comercios fijado por un test y dos textos de importación fuera |
| [#1368](https://github.com/jur211296/Yala/pull/1368) | merged | sí | feat(flujo): la fila de la partida del mes nombra su motivo |
| [#1369](https://github.com/jur211296/Yala/pull/1369) | merged | sí | Cerrar sesión sin congelarse y con techo en sus esperas; dos pruebas de interfaz al día (2.3.1) |
| [#1370](https://github.com/jur211296/Yala/pull/1370) | merged | sí | La tanda 2 «cortada por tiempo» del PR de pruebas inestables nunca consiguió máquina (ticket) |
| [#1371](https://github.com/jur211296/Yala/pull/1371) | merged | sí | fix(presupuestos): el chip de categorías nombra la categoría y fuera siete textos del perfil viejo |
| [#1372](https://github.com/jur211296/Yala/pull/1372) | merged | sí | fix(bandeja): el aviso del banco ya no se pierde entre dos teléfonos |
| [#1373](https://github.com/jur211296/Yala/pull/1373) | merged | sí | Estadísticas cede al calcular, presupuestos por pasos desde Ajustes y el glosario a salvo (2.3.1) |
| [#1374](https://github.com/jur211296/Yala/pull/1374) | merged | sí | fix(pagos-planificados): el asistente pregunta la cuenta antes del monto y el pago de hoy entra en la Bandeja al guardar |
| [#1375](https://github.com/jur211296/Yala/pull/1375) | merged | sí | docs(qa): barrido final de 2.3.1 — la subida puede seguir |

Ninguno abierto ni cerrado sin merge. El del aviso del banco (#1372) tenía la tanda 1 de pruebas en rojo por «The job
was not acquired by Runner» (GitHub sin máquina, no código); se relanzó a las 18:57, pasó y se mergeó a las 19:22.

## Cards de 2.3.1 (158)

- **142 done.** Citan 73 PR: todos mergeados y dentro de `origin/2.3.1`, salvo tres que no son de la app: dos pruebas del
  ruleset cerradas a propósito (#1285, #1286) y el merge de 1.0 hacia la rama 2.4 (#1317; su gemelo hacia 2.3.1, #1316,
  está dentro). 21 cards done no enlazan PR (decisiones, mediciones y docs).
- **5 en curso**, todas con su PR ya dentro: el barrido final (#1375), el aviso del banco (#1372), las dos del pago
  planificado (#1374) y esta subida. Su sesión las mueve al cerrar.
- **11 en backlog:**
  - Pasan a la rama siguiente, a propósito: cuarentena de pruebas inestables y su promoción del 8-dic, lote L06 del CI
    (cuarentena y medición del 8-dic), medir el CI de macOS una semana después, las tres pruebas inestables que se
    cierran el 17-dic (foto del widget por etapas, `PanelVueltaSinRecalcularTests`, el loop de `GroupsSyncClientTests`)
    y quitar los merge drivers de los índices.
  - Hallazgos del barrido final, no frenan: cerrar sesión sin iCloud que confirme (media), texto de accesibilidad máximo
    en Flujo de caja (baja), título del Panel sin nombre propio (baja).
  - Reusar gasto de grupo: su prueba de interfaz cae también en `origin/2.3.1` limpio (la encontró el gate del pago
    planificado). Aún no se sabe si es la prueba o la app; el barrido final no vio fallo en Compartido y grupos. No frena:
    no es una card done ni un PR abierto.
