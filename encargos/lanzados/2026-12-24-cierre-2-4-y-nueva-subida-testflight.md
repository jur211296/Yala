Yala
# Cierre de Yala 2.4: recoger los PR pendientes, comprobar que está todo 2.4 y subir la nueva build a TestFlight
---
card: YAL-766
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-24
pruebas-pesadas: si
depende: Yala/barrido-2-4-tras-los-tres-lotes
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-4-build-9/, tickets/done/cierre-2-4-y-nueva-subida-testflight.md
---

Escrito: 2026-12-24. Jürgen pidió ese día: «después de todo quiero un barrido y una subida nueva a TestFlight que asegure que tiene todo 2.4» (t2572u), y eligió sumar antes los 3 lotes de la mañana (grupos y saldo, detalles de conciliación y Bandeja, y revisión nocturna y CI) (t2572s13927). Es la quinta y última sesión de esta tanda. La cola hace que arranque cuando haya cerrado el barrido de 2.4, que a su vez espera a los tres lotes. Esta sesión es la excepción pedida por Jürgen: sí recoge los PR abiertos de 2.4, resuelve sus conflictos y espera su CI y su merge hasta dejar `2.4` verde, antes de subir a TestFlight.

## Contexto

- Receta: la de la subida de la build 8 de 2.4 (`docs/qa/testflight-2-4-build-8/inventario.md` y sus notas de «Qué probar», `tickets/done/cierre-2-4-y-testflight.md`) y el runbook del repo (`docs/RELEASE-CHECKLIST-2.1.md`). El procedimiento es el mismo; no lo reinventes.
- Al escribir esto, `origin/2.4` tiene `CURRENT_PROJECT_VERSION = 8` y `MARKETING_VERSION = 2.4`. El número de build siguiente lo da `asc builds next-build-number --app 6758253109 --version 2.4 --platform IOS`; si no es 9, usa el que dé `asc` y nombra la carpeta `docs/qa/testflight-2-4-build-<n>/` con ese número.
- El barrido anterior deja su nota en `tickets/done/barrido-2-4-tras-los-tres-lotes.md` con la línea «La subida puede seguir: sí/no». Léela primero.
- `scripts/asc-preflight.sh` frena la subida si la build sale sin Sentry (SENTRY_DSN vacío, sin sustituir, cortado o sin @) y si falta en Production de iCloud un campo que la app escribe.
- Firma: `Yala.xcodeproj` y `.asc/ExportOptions.plist` usan firma automática. El 24-dic se activó Broadcast Capability en los App IDs `com.jurgenschmidt.yala` y `com.jurgenschmidt.yala.dev`, lo que invalida los perfiles existentes; `-allowProvisioningUpdates` los regenera al archivar. Si aun así la firma falla, `BLOQUEANTE:` con la salida exacta.
- Al escribir esto seguían abiertos contra `2.4`: #1705, #1703, #1701, #1700 y #1695 (este último solo docs del video demo), más los PR que dejen los tres lotes y el barrido.

## Paso 0 · recoger lo pendiente y dejar 2.4 verde

1. `git fetch`. Si el barrido dice «La subida puede seguir: no» o dejó un `BLOQUEANTE:` crítico sin resolver, detente y repórtalo como `BLOQUEANTE:` sin subir una build rota.
2. `gh pr list -R jur211296/Yala --state open --base 2.4`. Para cada PR abierto de 2.4 que deba entrar: si tiene conflictos, resuélvelos en su rama (sin force-push que pierda commits ajenos) y súbela; si está en rojo, clasifícalo (falso o cancelado: re-run; real: arreglo chico en su rama); si está verde sin merge, activa o completa el auto-merge. Espera a que entren, revisando cada pocos minutos y escribiendo avance. Si un PR no puede entrar por un motivo real, déjalo fuera, sigue con todo lo demás y deja escrito en las notas, el inventario y el cierre qué pieza no viene y por qué. #1695 (docs del video demo) puede entrar si está listo; si no, no frena la build.
3. Cuando no quede ningún PR de 2.4 abierto que deba entrar, comprueba que el último commit de `origin/2.4` tiene sus checks en verde. Si hay un rojo real en `2.4`, arréglalo con un PR chico contra `2.4` y espera a que entre.
4. Comprueba que todo 2.4 está adentro: cruza la lista de PR mergeados a `2.4` desde la build 8 y las cards de 2.4 hechas desde entonces con la base archivada, y deja la tabla en el inventario.
5. Comprueba que la build lleva Sentry activo: SENTRY_DSN con valor válido en la configuración de la máquina donde archivas (sin imprimirlo). Si la build saldría sin Sentry, no subas: `BLOQUEANTE:`.
6. Compila limpio desde `origin/2.4` (Release, scheme Yala).

## Qué se pide

1. Base de la build: `origin/2.4` al terminar el paso 0.
2. Inventario en `docs/qa/testflight-2-4-build-9/inventario.md`: tabla de los PR con base `2.4` desde la build 8 (número, título, estado, commit de merge, si está en la base archivada) y las cards de 2.4 hechas desde entonces.
3. Despliegues previos, solo lectura (ninguno lo haces tú): iCloud (`cktool export-schema` de Producción, contenedores yala y yala.dev, y las pruebas de paridad de esquema), Supabase (migraciones nuevas desde la build 8 y `docs/RUNBOOK-staging-ddl.md`) y el Worker del gateway (`/config` frente a los manifiestos; incluye las migraciones D1 nuevas, como `0012_correo_tarjeta_canal.sql`). Si falta algo en Producción que la app necesita, `BLOQUEANTE:` con el nombre exacto; lo que solo usa la web y no frena la app va anotado para Dan.
4. Versión y build: `MARKETING_VERSION = 2.4`; `CURRENT_PROJECT_VERSION` = el siguiente libre según `asc`, igual en todos los bloques del `project.pbxproj`.
5. Archiva y sube como la build 8: `asc xcode archive` con firma automática (`-allowProvisioningUpdates`), `bash scripts/asc-preflight.sh <ruta-al-.xcarchive>` antes de subir (si frena, no edites el script y no subas: `BLOQUEANTE:` con su salida), exporta y sube con `asc xcode export --wait`. Confirma con `plutil` versión y build en la app y en cada `.appex`, las extensiones dentro de `PlugIns/` y firmadas (`codesign --verify --deep --strict`), los dSYM en Sentry, la distribución al grupo interno «Test interno» y que App Store Connect la procesó (VALID) sin avisos nuevos.
6. Notas de prueba en español neutro latinoamericano y en lenguaje de usuario en `docs/qa/testflight-2-4-build-9/notas-que-probar.txt`, con la forma de las de la build 8: qué trae frente a la build 8, qué probar primero, qué pieza no viene si alguna, hallazgos conocidos que no frenan. Pégalas en TestFlight como «Qué probar» (es-MX).
7. Si algo de App Store Connect requiere una acción manual que no puedas hacer desde la máquina, no lo inventes: déjalo exacto en «Necesita de ti» (qué pantalla, qué botón, qué falta).
8. Registro en `tickets/done/cierre-2-4-y-nueva-subida-testflight.md`. Un PR contra `2.4` con versión, notas, inventario y registro.

## Cómo se sabe que está bien

- No queda ningún PR de 2.4 abierto que deba entrar, o los que quedan fuera están explicados; `origin/2.4` en verde; la tabla confirma que todo 2.4 está en la base archivada.
- La nueva build de 2.4 (la siguiente a la build 8) aparece procesada en TestFlight para el grupo interno, con Sentry activo, el preflight en OK y las extensiones firmadas; el cierre trae el número de build, la base archivada y la tabla de PR.
- O la subida no se hizo por un `BLOQUEANTE:` real, explicado para Jürgen.

## Qué NO hay que tocar

- No enviar a la tienda ni a grupos externos. No despliegues gateway, web, conector ni Supabase; nada en el esquema de iCloud de producción (solo Development; a producción solo Dan con autorización). No enciendas en producción la bandera de los canales de difusión.
- Datos reales de Jürgen: no se tocan. En el iPhone 14 de QA solo Debug-Dev, nunca cerrar sesión ni desinstalar, reinstalar o actualizar TestFlight; nunca el iPhone personal de Jürgen. Yala Dev solo con `test@yala-app.pe`.
- Los `.ckdb` sin commitear de `~/Yala` no se tocan. Nada que gaste dinero fuera del plan de Claude.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.

## Pruebas y dispositivos

- Un simulador como mucho y solo para una pasada corta si el barrido dejó dudas. Permiso explícito para un segundo simulador (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP, solo con Debug-Dev y si de verdad hace falta.
- Al arrancar y al cerrar: borra el DerivedData de esta sesión, el `.xcarchive` temporal y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores usados, sin preguntar.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Entrega un artifact visual de Claude con versión y build, base archivada, tabla de PR, estado de Sentry, despliegues medidos, qué probar primero y hallazgos conocidos. El cierre lo enlaza. Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.

## Cierre

Termina con `/cerrar-total`. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».
