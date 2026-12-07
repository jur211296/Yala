# Subida de 2.3.1 con el logo y Flujo de caja — inventario (no subida)

Medido el 6-dic-2026 de 20:50 a 21:15 (Lima) sobre `e6e5210a9` y otra vez a las 22:49 sobre `c2f11d70c`, en la Mini.

## Veredicto (6-dic, 22:50 Lima): se sube la build 4

**Primera medición (21:15): frenada.** A Producción le faltaba `scheduled_payments.brand_logo_id` y los dos gateways
anunciaban `manifestVersion` 13 frente a 14 del repo. Jürgen eligió desplegar y relanzar, y Dan desplegó g41_01.

**Segunda medición (22:49), en solo lectura:**

- **Supabase:** `qa/cloud/g41_01-remote.sh <staging|production> state` → `brand_logo_id`, `text`, nullable, en los dos.
- **Worker del gateway:** `/config` de staging y de producción → `"manifestVersion":14`, igual que `capability_manifest.json`.
- **iCloud:** `cktool export-schema` de Producción, `yala` y `yala.dev`, sin error y con `CD_InboxDraft.CD_chosenGroupID`.
- **Barrido:** su PR (#1360) ya está mergeado en `origin/2.3.1` (`c2f11d70c`), que es la base del archivado.

## Lo demás, medido

- **Número:** `asc builds next-build-number --app 6758253109 --version 2.3.1` → 4 (última procesada y subida: 3).
  `MARKETING_VERSION` 2.3.1 y `CURRENT_PROJECT_VERSION` 4 en los 24 bloques.
- **iCloud:** `cktool export-schema` de Producción, `iCloud.com.jurgenschmidt.yala` y `.dev`: exportan sin error y tienen
  `CD_InboxDraft.CD_chosenGroupID`. Ningún modelo de SwiftData cambió desde la build 3 (`git diff` de `Yala/Models`
  sin propiedades nuevas), así que el esquema que validó la build 3 sigue bastando. `PersonalCloudKitSchemaParityTests` lo
  cubre el preflight, que falla si `pendingProductionDeploy` no está vacío.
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
| [#1360](https://github.com/jur211296/Yala/pull/1360) | merged (22:11) | sí | Barrido de QA de 2.3.1 (solo docs y una prueba de interfaz; «la subida puede seguir: sí») |

Ninguno cerrado sin merge. Todo 2.3.1 está en `origin/2.3.1` y en la build 4.

## Cards de 2.3.1

Ninguna card done fuera de la rama. En curso: el barrido, el logo, Flujo de caja y esta subida. El barrido dejó un hallazgo
(«finan-ciera» con texto al máximo), de gravedad baja y anterior a 2.3.1: no frena.
