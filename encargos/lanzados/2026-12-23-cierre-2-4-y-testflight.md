Yala
# Cierre de Yala 2.4: recoger los PR abiertos, dejar 2.4 verde y subirla a TestFlight
---
card: YAL-735
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
pruebas-pesadas: si
depende: Yala/barrido-final-2-4, Yala/lote-pruebas-y-repo-2-4, Yala/lote-chico-conciliacion-bandeja, Yala/conciliacion-ia-parejas, Yala/conciliacion-cuotas, Yala/mascota-esperas-2-asistentes-pieza-comun, Yala/mascota-esperas-3-voz-foto-aviso-banco, Yala/mascota-esperas-4-cuenta-icloud-nube-divisa-invitacion, Yala/dinero-1-devoluciones, Yala/dinero-2-grupos-ventas-tarjetas-panel, Yala/nocturna-interfaz-vuelve-a-correr, Yala/openai-token-dominio
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-4-build-8/, tickets/done/cierre-2-4-y-testflight.md
---

Escrito: 2026-12-23. Jürgen lo pidió ese día (t2558u: «metamos al final de la cola un barrido y luego una sesion que espere que entre todo, solucione los conflictos, espere y cierre bien 2.4 y suba a testflight esa version»). Es la cuarta y última sesión del cierre de 2.4. La cola hace que arranque cuando hayan cerrado el barrido final (YAL-734) y las demás sesiones de 2.4 encoladas. Esta sesión es la excepción pedida por Jürgen: sí recoge los PR abiertos de 2.4, resuelve sus conflictos y espera su CI y su merge hasta dejar `2.4` verde, antes de subir a TestFlight.

## Contexto

- Receta: la de la subida de la build 7 de 2.4 (`docs/qa/testflight-2-4-build-7/inventario.md` y `notas-que-probar.txt`, `tickets/done/subida-testflight-2-4-b7.md`, encargo `encargos/lanzados/2026-12-21-subida-testflight-2-4-b7.md`) y el runbook del repo (`docs/RELEASE-CHECKLIST-2.1.md`). El procedimiento es el mismo; no lo reinventes.
- Al escribir esto, `origin/2.4` tiene `CURRENT_PROJECT_VERSION = 7` y `MARKETING_VERSION = 2.4`. El número de build siguiente lo da `asc builds next-build-number --app 6758253109 --version 2.4 --platform IOS`; si no es 8, usa el que dé `asc` y nombra la carpeta `docs/qa/testflight-2-4-build-<n>/` con ese número.
- El barrido anterior deja su nota en `tickets/done/barrido-final-2-4.md` con la línea «La subida puede seguir: sí/no». Léela primero.
- `scripts/asc-preflight.sh` frena la subida si la build sale sin Sentry (SENTRY_DSN vacío, sin sustituir, cortado o sin @) y si falta en Production de iCloud un campo que la app escribe.
- Al escribir esto seguían abiertos contra `2.4`: #1653 (ayuda de widgets y logos de los asistentes), #1664, #1671, #1676, #1678 y #1679, todos con auto-merge y algunos con checks en rojo o cancelados.

## Paso 0 · recoger lo pendiente y dejar 2.4 verde

1. `git fetch`. Si el barrido dice «La subida puede seguir: no» o dejó un `BLOQUEANTE:` crítico sin resolver, detente y repórtalo como `BLOQUEANTE:` sin subir una build rota.
2. `gh pr list -R jur211296/Yala --state open --base 2.4`. Para cada PR abierto de 2.4: si tiene conflictos, resuélvelos en su rama (sin force-push que pierda commits ajenos) y súbela; si está en rojo, clasifícalo (falso o cancelado: re-run; real: arreglo chico en su rama); si está verde sin merge, activa o completa el auto-merge. Espera a que entren, revisando cada pocos minutos y escribiendo avance. Si un PR no puede entrar por un motivo real, déjalo fuera, sigue con todo lo demás y deja escrito en las notas, el inventario y el cierre qué pieza no viene y por qué.
3. Cuando no quede ningún PR de 2.4 abierto que deba entrar, comprueba que el último commit de `origin/2.4` tiene sus checks en verde. Si hay un rojo real en `2.4`, arréglalo con un PR chico contra `2.4` y espera a que entre.
4. Comprueba que la build lleva Sentry activo: SENTRY_DSN con valor válido en la configuración de la máquina donde archivas (sin imprimirlo). Si la build saldría sin Sentry, no subas: `BLOQUEANTE:`.
5. Compila limpio desde `origin/2.4` (Release, scheme Yala).

## Qué se pide

1. Base de la build: `origin/2.4` al terminar el paso 0.
2. Inventario en `docs/qa/testflight-2-4-build-8/inventario.md`: tabla de los PR con base `2.4` desde la build 7 (número, título, estado, commit de merge, si está en la base archivada) y las cards de 2.4 hechas desde entonces.
3. Despliegues previos, solo lectura (ninguno lo haces tú): iCloud (`cktool export-schema` de Producción, contenedores yala y yala.dev, y las pruebas de paridad de esquema), Supabase (migraciones nuevas desde la build 7 y `docs/RUNBOOK-staging-ddl.md`) y el Worker del gateway (`/config` frente a los manifiestos). Si falta algo en Producción que la app necesita, `BLOQUEANTE:` con el nombre exacto; lo que solo usa la web y no frena la app va anotado para Dan.
4. Versión y build: `MARKETING_VERSION = 2.4`; `CURRENT_PROJECT_VERSION` = el siguiente libre según `asc`, igual en todos los bloques del `project.pbxproj`.
5. Archiva y sube como la build 7: `asc xcode archive` con firma automática (`-allowProvisioningUpdates`), `bash scripts/asc-preflight.sh <ruta-al-.xcarchive>` antes de subir (si frena, no edites el script y no subas: `BLOQUEANTE:` con su salida), exporta y sube con `asc xcode export --wait`. Confirma con `plutil` versión y build en la app y en cada `.appex`, las extensiones dentro de `PlugIns/` y firmadas (`codesign --verify --deep --strict`), los dSYM en Sentry, la distribución al grupo interno «Test interno» y que App Store Connect la procesó (VALID) sin avisos nuevos.
6. Notas de prueba en español neutro latinoamericano y en lenguaje de usuario en `docs/qa/testflight-2-4-build-8/notas-que-probar.txt`, con la forma de las de la build 7: qué trae frente a la build 7, qué probar primero, qué pieza no viene si alguna, hallazgos conocidos que no frenan. Pégalas en TestFlight como «Qué probar» (es-MX).
7. Si algo de App Store Connect requiere una acción manual que no puedas hacer desde la máquina, no lo inventes: déjalo exacto en «Necesita de ti» (qué pantalla, qué botón, qué falta).
8. Registro en `tickets/done/cierre-2-4-y-testflight.md`. Un PR contra `2.4` con versión, notas, inventario y registro.

## Cómo se sabe que está bien

- No queda ningún PR de 2.4 abierto que deba entrar, o los que quedan fuera están explicados; `origin/2.4` en verde.
- La nueva build de 2.4 aparece procesada en TestFlight para el grupo interno, con Sentry activo, el preflight en OK y las extensiones firmadas; el cierre trae el número de build, la base archivada y la tabla de PR.
- O la subida no se hizo por un `BLOQUEANTE:` real, explicado para Jürgen.

## Qué NO hay que tocar

- No enviar a la tienda ni a grupos externos. No despliegues gateway, web, conector ni Supabase; nada en el esquema de iCloud de producción (solo Development; a producción solo Dan con autorización).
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
- Entrega un artifact visual de Claude con versión y build, base archivada, tabla de PR, estado de Sentry, despliegues medidos, qué probar primero y hallazgos conocidos. El cierre lo enlaza.

## Cierre

Termina con `/cerrar-total`. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

Decidido el 23-dic, 23:20 (Lima), en nocturno y sin preguntar:

1. **Los 15 PR entran por una rama de integración**, no uno a uno. Todos son míos de recoger, ninguno tiene un rojo de prueba
   y GitHub da 1 o 2 máquinas macOS: por separado son unas 25 tandas en cola y cada merge vuelve a mover a los demás. La
   rama lleva sus puntas sin reescribir, así que GitHub los marca mergeados al entrar. Mismo método que el 17-dic.
2. **El arreglo de #1685 con #1693 va dentro de esa rama**, tomado del parche del barrido.
3. **El número de build también va dentro**, para archivar exactamente un commit de `origin/2.4` y no pagar otro CI de iOS.
   Las notas, el inventario y el registro van en un segundo PR, solo de documentos.
4. **#1695 queda fuera:** borrador, sin auto-merge, material de la tienda de OpenAI. No es de la app.
5. **La interfaz no se repite entera:** el barrido corrió 66 de 66 sobre la misma suma de PR y agotó el tope de 30 min. Aquí
   corre la unitaria entera y solo la interfaz que toque el arreglo.
6. **No se cancela ninguna corrida ajena del CI**, tampoco la nocturna.
