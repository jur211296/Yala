---
id: 2026-12-04-testflight-2-3-1-build-1
status: done
priority: high
area: "release, testflight"
created: 2026-12-04
updated: 2026-12-04
source: "Encargo de Jürgen (4-dic, 10:55 y 11:01 Lima): subir 2.3.1 con build 1 a TestFlight para el grupo interno"
---

# Yala 2.3.1 (1) a TestFlight

## Qué entró desde la 2.3 (16)

Base del archivo: `origin/2.3.1` en el merge de la limpieza técnica dos (PR #1319). No había PR abiertos contra `2.3.1`.

| Lo que se ve | PR |
|---|---|
| «Solo gastos»: cuentas sin saldos, Estadísticas sin ingresos, gastos sin «-», widget, Yala IA y Exportar | #1290, #1291, #1292, #1293, #1304 |
| Un solo «+» en Panel, Registros, Estadísticas y Grupos; Estadísticas y Registros calculan menos | #1289 |
| Primer uso: crear la primera cuenta desde la hoja; Grupos sin espera ni aviso falso | #1288 |
| Compartido: tu registro sigue la categoría del grupo si no la tocaste | #1311 |
| Dividir una boleta y recibos de grupo: «entre todos» sin coma, céntimo justo, «(tú)» | #1294 |
| Grupos: guardados que fallan no dejan nada a medias; Yala IA no guarda una deuda a ciegas | #1302, #1312 |
| Bandeja: chips de descripción, emparejar por importe, «Ya lo apunté: elegir el registro» | #1307, #1298 |
| Bandeja con IA (apagada en producción, `BANDEJA_IA = "off"`) | #1297 |
| Pagos planificados: saltar o asociar retira solo su pendiente y no adelanta la próxima | #1308, #1318 |
| Apple Pay sin el permiso de IA no envía nada; legal en nl, pl, ja y zh | #1300 |
| Sentry sin la ciudad (la app; el gateway no está desplegado) | #1315 |

Sin cambio visible: #1305, #1310, #1319. El resto (20 PR) es CI, docs, web o proceso.

## Subida

- **2.3.1 (1).** App Store Connect no tenía ninguna build ni subida de 2.3.1 (`asc builds next-build-number --version
  2.3.1` = 1). `MARKETING_VERSION` y `CURRENT_PROJECT_VERSION` en los 24 bloques. La exportación va con
  `manageAppVersionAndBuildNumber` en `false` (en la 16 iba en `true`) para que Xcode no cambie el número.
- **Otros lugares que fijan la versión:** ninguno. Info.plist de widgets lee las variables; Sentry y Ajustes leen el
  bundle. `WhatsNewConfig` compara major.minor, así que 2.3.1 enseña las Novedades de 2.3. `MIN_SUPPORTED_BUILD` = 0
  en los dos entornos: bajar de 16 a 1 no fuerza actualización.
- **iCloud:** `cktool export-schema` de Producción de `yala` y `yala.groups` igual al repo; `PersonalCloudKitSchemaParityTests`
  y las suites que leen los esquemas, 28 casos en 5 suites en verde.
- **Archivo y paquete:** app y las tres extensiones en 2.3.1 (1) (`plutil`). `YalaNotificacionSinDuplicar` en `PlugIns/`,
  «Apple Distribution» en el `.ipa` con `group.com.jurgenschmidt.yala`; `codesign --verify --deep --strict` pasa.
- **`scripts/asc-preflight.sh`:** OK, sin campos de iCloud pendientes.
- **Sentry:** dSYM subidos y commits asociados a `com.jurgenschmidt.yala@2.3.1+1`.
- **App Store Connect:** subida `COMPLETE`, build `VALID`, interna `IN_BETA_TESTING` en «Test interno» (acceso a todas
  las builds). «Qué probar» (es-MX, 2.795 caracteres) cargado al subir. No se envió a revisión beta ni de App Store.

## Notas y guía

- «Qué probar» (es-MX): `docs/qa/testflight-2-3-1-build-1/notas-que-probar.txt`.
- Guía de novedades: `docs/guias/novedades-2-3/delta_2026_12_04_2_3_1_build1.json`, 21 ítems nuevos con `build` "2.3.1-1".

## Conocido (barrido del iPhone 14, no frena la build)

- Yala IA con «Solo gastos»: la presentación habla de ingresos y «¿Cuánto dinero tengo?» no da lo gastado.
- «Crear mi primer grupo» con una cuenta completa llega a Compartido sin el formulario si Yala no se reabre.

## Fuera

- Pase de estrés: no aplica, la subida no cambia la interfaz.
- Pruebas de interfaz: ninguna; no se tocó código de la app.
