# Subida de 2.3.1 con el logo y Flujo de caja — inventario (no subida)

Medido el 6-dic-2026 de 20:50 a 21:15 (Lima), en la Mini, sobre `origin/2.3.1` en `e6e5210a9`.

## Veredicto: no se sube la build 4

El servidor no tiene todavía lo que necesita el logo del catálogo en Modo Nube. El encargo pide no subir en ese caso.

- **Supabase:** a Producción le falta la columna `scheduled_payments.brand_logo_id`
  (`bash qa/cloud/g41_01-remote.sh production state` → `[]`). Tampoco está en staging.
- **Worker del gateway:** staging y producción anuncian `manifestVersion` 13; el repo
  (`capability_manifest.json`) está en 14.

La app no se rompe con un servidor v13: declara la versión más baja entre la suya y la del Worker, y el logo elegido a mano
se queda en el teléfono hasta que el servidor llegue a v14. Por eso es un freno de la cadena y no un riesgo para quien la use.

### Qué desbloquea (lo hace Dan, en este orden; runbook `docs/RUNBOOK-staging-ddl.md`, entrada g41_01)

1. `bash qa/cloud/g41_01-remote.sh staging apply`
2. Desplegar el Worker v14 en staging y comprobar `curl -s -A yala https://yala-gateway-staging.misty-surf-6866.workers.dev/config` → `"manifestVersion":14`.
3. `bash qa/cloud/g41_01-remote.sh production apply`
4. Desplegar el Worker v14 en producción y comprobar lo mismo con `yala-gateway-production`.

Después, relanzar esta subida: el resto ya está medido abajo.

## Lo demás, medido

- **Número:** `asc builds next-build-number --app 6758253109 --version 2.3.1` → 4 (última procesada y subida: 3).
  `MARKETING_VERSION` 2.3.1 y `CURRENT_PROJECT_VERSION` 3 en los 24 bloques; no se tocó.
- **iCloud:** `cktool export-schema` de Producción, `iCloud.com.jurgenschmidt.yala` y `.dev`: exportan sin error y tienen
  `CD_InboxDraft.CD_chosenGroupID`. Ningún modelo de SwiftData cambió desde la build 3 (`git diff` de `Yala/Models`
  sin propiedades nuevas), así que el esquema que validó la build 3 sigue bastando. `PersonalCloudKitSchemaParityTests` no
  se corrió: sin subida no aporta.
- **Supabase producción, g40:** `inbox_drafts.chosen_group_id` existe.

## PR con base 2.3.1 desde la subida de la build 3

| PR | Estado | Dentro de `origin/2.3.1` | Título |
|---|---|---|---|
| [#1350](https://github.com/jur211296/Yala/pull/1350) | merged | sí | Yala 2.3.1 (3) en TestFlight |
| [#1351](https://github.com/jur211296/Yala/pull/1351) | merged | sí | Estabilidad 2.3.1 |
| [#1352](https://github.com/jur211296/Yala/pull/1352) | merged | sí | Tirones 2.3.1 · 8 |
| [#1353](https://github.com/jur211296/Yala/pull/1353) | merged | sí | Guía de novedades republicada con la 2.3.1 (3) |
| [#1354](https://github.com/jur211296/Yala/pull/1354) | merged | sí | Los 3 commits de 2.4 pasan a 2.3.1 |
| [#1355](https://github.com/jur211296/Yala/pull/1355) | merged | sí | Claridad en Salud financiera y pagos |
| [#1356](https://github.com/jur211296/Yala/pull/1356) | merged | sí | La Bandeja busca el movimiento del banco desde la notificación |
| [#1357](https://github.com/jur211296/Yala/pull/1357) | merged | sí | Sentry sin vigilante ni enganches que cuesten fluidez |
| [#1358](https://github.com/jur211296/Yala/pull/1358) | merged | sí | Flujo de caja: el mes cuadra con su partida |
| [#1359](https://github.com/jur211296/Yala/pull/1359) | merged | sí | El logo del catálogo elegido a mano viaja en Modo Nube |
| [#1360](https://github.com/jur211296/Yala/pull/1360) | abierto, auto-merge, CI en curso | no | Barrido de QA de 2.3.1 (solo docs y una prueba de interfaz; «la subida puede seguir: sí») |

Ninguno cerrado sin merge. Todo el código de la app de 2.3.1 está en `origin/2.3.1`.

## Cards de 2.3.1

Ninguna card done fuera de la rama. En curso: el barrido, el logo, Flujo de caja y esta subida. El barrido dejó un hallazgo
(«finan-ciera» con texto al máximo), de gravedad baja y anterior a 2.3.1: no frena.
