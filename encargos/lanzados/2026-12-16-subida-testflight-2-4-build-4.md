Yala
# Subir Yala 2.4 (build 4) a TestFlight con la mascota y el rediseño de la Bandeja
---
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-4-build-4/, tickets/backlog/2026-12-15-subida-testflight-2-4-build-4.md, tickets/done/2026-12-15-subida-testflight-2-4-build-4.md
cierre: cierra-sola
esfuerzo: medium
card: YAL-481
depende: Yala/destrabe-diario-2026-12-15, Yala/arreglo-conflictos-mascota-bandeja, Yala/arreglo-conflictos-mascota-resto
---

Escrito el 15-dic 2026 a las 22:10 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 15-dic a las 22:08 (en chat, a la pregunta de si encolar un build 4 cuando entren el rediseño de la Bandeja y las demás piezas de la mascota: «Si»). Quiere ver en TestFlight el rediseño de la Bandeja, que no llegó al build 3. Build para el grupo interno; no se envía a la tienda. Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». card YAL-481, https://linear.app/yala-pe/issue/YAL-481.

Esta sesión arranca en la cola después del destrabe nocturno (`Yala/destrabe-diario-2026-12-15`, ya cumplido) y de las dos sesiones que arreglan los conflictos de los PR de la mascota (`Yala/arreglo-conflictos-mascota-bandeja`: PR 1501, 1498 y 1493; `Yala/arreglo-conflictos-mascota-resto`: PR 1496, 1494 y 1492). Jürgen autorizó unir los seis arreglos en esas dos el 16-dic a las 10:27 (Lima). Que hayan cerrado no garantiza que sus PR ya estén mergeados: lo compruebas tú en el paso 0, sin esperar a nadie.

## Paso 0 · ¿qué entró a 2.4 y la subida puede seguir?
1. `git fetch`. Para cada PR de esta lista anota si su commit de merge está dentro de `origin/2.4` (`gh pr view <n> --json state,mergeCommit` y `git merge-base --is-ancestor`):
   - **#1501** · Bandeja con encabezado compacto y Yala IA en el (i). **Es lo que Jürgen quiere ver.**
   - #1492, #1493, #1494, #1496, #1497 · las demás piezas de la mascota (chat, vacíos y errores, (i) de ayuda, presupuestos…).
   - #1498, #1499, #1486.
   Anota el resultado en el inventario y en las notas de prueba. **No esperes** CI ni merge de ninguno, ni dentro de la sesión ni con reintentos.
2. Si **#1501 no está dentro de `origin/2.4`**, **no subas**: deja checkpoint recuperable, mueve la card a «Espera decisión» para Jürgen con el motivo en lenguaje de usuario («el rediseño de la Bandeja todavía no entró a 2.4, por eso no subí el build 4») y la tabla de qué entró y qué no, y cierra sin subir (sin `/cerrar-total` a ciegas: cierre a nivel sesión, como pide el modo nocturno).
3. Si #1501 entró pero falta alguno de los demás, **sube igual** y anota en las notas de TestFlight qué piezas no vienen en esta build.

## Contexto
- Receta: la de la subida de la build 3 de 2.4 (`docs/qa/testflight-2-4-build-3/inventario.md` y `notas-que-probar.txt`, PR #1502) y las de las builds 1 y 2 (`docs/qa/testflight-2-4-build-1/`, `docs/qa/testflight-2-4-build-2/`). Léelas primero; el procedimiento es el mismo, no lo reinventes.
- Es la **build 4** de 2.4. La build 3 se subió con el PR #1502, mergeado el 15-dic a las 20:57 (Lima); su base archivada está en su inventario. Lo que trae la 4 sale de `git log --first-parent <base-build-3>..origin/2.4`: sobre todo la mascota Yala IA en la Bandeja (encabezado compacto, Yala IA en el (i)), en el chat, en vacíos y errores, en los (i) de ayuda y en presupuestos, más lo que haya entrado.
- No hay barrido previo para esta build. Lo nuevo desde la build 3 que sea código de la app: corre sus pruebas filtradas y una pasada corta en simulador de lo que cambia (la Bandeja primero). Si algo cae de forma que rompe la app, no subas: `BLOQUEANTE:` con la lista y card «Espera decisión».

## Qué se pide
1. **Base de la build.** `origin/2.4` en el momento del paso 0. Haz la rama de versión desde esa base. Lo que entre después no va en la build 4: anótalo como «para la build 5».
2. **Inventario.** Tabla de los PR con base `2.4` desde el #1486 (número, título, estado, si su commit está en la base) y las cards de 2.4 hechas desde la build 3 con su PR dentro. Si una card done no tiene su PR en la base, márcala «no entra en la build 4». Los PR de solo documentos que sigan abiertos no frenan.
3. **Despliegues previos, solo lectura (ninguno lo haces tú).**
   - iCloud: `cktool export-schema` de Producción, contenedores `yala` y `yala.dev`, y `PersonalCloudKitSchemaParityTests`. Si un `@Model` cambió desde la build 3 y a Producción le falta un campo, `BLOQUEANTE:`: el esquema a Producción solo lo despliega Dan con autorización de Jürgen; tú no tocas los `.ckdb` ni el esquema.
   - Supabase: migraciones nuevas desde la build 3 (`git diff <base-build-3> <base> -- '*.sql' qa/cloud gateway/migrations`) y el runbook (`docs/RUNBOOK-staging-ddl.md`). Si algo falta en Producción, `BLOQUEANTE:` con el nombre exacto y el comando: lo despliega Dan.
   - Worker del gateway: `manifestVersion` y `groupsManifestVersion` de `/config` frente a `capability_manifest.json` y `group_capability_manifest.json`. Si anuncia menos de lo que la app necesita (por ejemplo, para Yala IA), `BLOQUEANTE:` para Dan.
4. **Versión y build.** `MARKETING_VERSION` = 2.4. `CURRENT_PROJECT_VERSION` = el siguiente libre según `asc builds next-build-number --app 6758253109 --version 2.4 --platform IOS` (debería ser 4), igual en todos los bloques del `project.pbxproj`. Si App Store Connect no acepta el número, `BLOQUEANTE:` con lo visto, sin inventar otro.
5. **Archiva y sube** como la build 3: `asc xcode archive` con firma automática (`-allowProvisioningUpdates`), `scripts/asc-preflight.sh <ruta-al-.xcarchive>` antes de subir (si frena, no edites el script y no subas: `BLOQUEANTE:` con su salida), exporta y sube con `asc xcode export --wait`. Confirma con `plutil` versión y build en la app y en cada `.appex`, las extensiones dentro de `PlugIns/` y firmadas (`codesign --verify --deep --strict`), los dSYM en Sentry con commits (`com.jurgenschmidt.yala@2.4+4`), la distribución al grupo interno «Test interno» y que App Store Connect la procesó (`VALID`) sin avisos nuevos.
6. **Notas de prueba** en español neutro latinoamericano y en lenguaje de usuario en `docs/qa/testflight-2-4-build-4/notas-que-probar.txt`, con la forma de las de la build 3: qué trae frente a la build 3 (el rediseño de la Bandeja primero); qué probar primero; qué piezas de la mascota no vienen todavía, si falta alguna; hallazgos conocidos que no frenan. Pégalas en TestFlight como «Qué probar» (es-MX). La guía de novedades no se toca.
7. Inventario en `docs/qa/testflight-2-4-build-4/inventario.md` con la tabla del paso 0. Un PR contra `2.4` en **auto-merge** con versión, notas e inventario.

## Cómo se sabe que está bien
- 2.4 build 4 aparece procesada en TestFlight para el grupo interno con el rediseño de la Bandeja dentro, el preflight terminó en OK, las extensiones van firmadas y el cierre trae el número de build, la base archivada y qué PR de la mascota entraron.
- O la subida no se hizo porque #1501 no había entrado (o por un `BLOQUEANTE:`), con checkpoint y card en «Espera decisión» que lo explica.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de la app: si un PR de la mascota está en conflicto o rojo, no lo arreglas tú; lo anotas. No despliegues gateway, web, conector, Supabase ni esquemas de iCloud. No publiques ni envíes a revisión de App Store.
- El iPhone 14 no se usa para probar con la cuenta real: solo confirma, si hace falta, que la build llega a TestFlight, sin actualizar TestFlight.
- Si la subida necesita algo que solo Jürgen o Dan pueden dar (credencial, clave, aprobación, un despliegue), pídelo con `BLOQUEANTE:`; no lo inventes. Accesos que falten: `preguntar-bot`.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (el esquema va solo a Development; un despliegue a producción solo lo hace Dan con autorización).
- iPhone 14 de QA (cuenta real de Jürgen con TestFlight): no modificar datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre); nada en Compartido ni en grupos; no cerrar sesión, no forzar restaurar, no desinstalar, reinstalar ni actualizar TestFlight; no conectar ni desconectar integraciones reales; ningún pago real.
- Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14: solo Debug-Dev. Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.

## Dependencias
La sesión arranca ya sobre la rama base del proyecto (para esta versión, `origin/2.4`), sin esperar CI ni merge del PR anterior; justo antes de abrir PR, `git fetch` + un solo rebase sobre esa rama base, y build/simulador (si aplica) una vez después. Solo si dos sesiones tocan el mismo archivo o una necesita el código de la otra, la segunda espera el merge. Un fallo de CI entra como sesión después de la viva, nunca encima. Si no dependen, no serialices por costumbre.

## Pruebas y dispositivos
- La máquina la asigna el coordinador. Un simulador como mucho y solo para las pruebas filtradas de lo nuevo desde la build 3: `xcodebuild build-for-testing -jobs 2` una sola vez sin simulador encendido y `test-without-building -only-testing:…`. Permiso para un segundo simulador (tope 2 en la Max, 1 en la Mini) o el iPhone 14 por DeviceMCP solo con Debug-Dev, si de verdad hace falta.
- Al arrancar y al cerrar: borra el DerivedData de esta sesión, el `.xcarchive` temporal y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores usados, sin preguntar.

## Entrega
- Artifact visual de Claude (no Markdown ni PDF) con versión y build, base archivada, la tabla de qué PR de la mascota entraron, el inventario, el estado de cada despliegue medido (y lo pendiente de Dan), qué probar primero y hallazgos conocidos. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-15-subida-testflight-2-4-build-4.md` (card YAL-481, https://linear.app/yala-pe/issue/YAL-481); al cerrar, pásalo a `tickets/done/2026-12-15-subida-testflight-2-4-build-4.md`.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción más robusta y lo anotas. Ninguna sesión inventa diseño.
- Si algo de este encargo contradice un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total (salvo el caso del paso 0 en que no se sube: ahí checkpoint y «Espera decisión»).
