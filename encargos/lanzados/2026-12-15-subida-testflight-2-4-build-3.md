Yala
# Subir Yala 2.4 build 3 a TestFlight si el barrido no dejó bloqueantes
---
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-4-build-3/, tickets/backlog/2026-12-15-subida-testflight-2-4-build-3.md, tickets/done/2026-12-15-subida-testflight-2-4-build-3.md
cierre: cierra-sola
esfuerzo: medium
card: YAL-468
escrito: 2026-12-15
depende: Yala/barrido-qa-2-4-build-3
---

Escrito el 15-dic 2026 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 15-dic a las 16:16 (en chat: «mete un barrido, luego un testflight y luego encola todos los lotes ya armados y todos los bugs sueltos medios»). Esta es la segunda de las dos sesiones: la subida. Arranca cuando cierra el barrido (`Yala/barrido-qa-2-4-build-3`, card YAL-467). Build para el grupo interno; no se envía a la tienda. Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». card YAL-468, https://linear.app/yala-pe/issue/YAL-468.

## Paso 0 · ¿la subida puede seguir?
1. Lee el cierre y el informe del barrido (`docs/qa/barrido-2-4-build-3/informe.md`), su commit medido y su línea «La subida puede seguir: sí/no». Si su PR aún no está dentro de `origin/2.4`, lee el informe desde su rama o su PR; **no esperes** su CI ni su merge.
2. Si dice «no», si cerró con `BLOQUEANTE:`, o no encuentras su informe ni su PR, **no subas**: checkpoint, card «Espera decisión» para Jürgen con el motivo en lenguaje de usuario y `BLOQUEANTE:` con lo que falta.
3. Si dice «sí», sigue.

## Contexto
- Receta: la de la subida de la build 2 de 2.4 (`docs/qa/testflight-2-4-build-2/inventario.md` y `notas-que-probar.txt`) y la de la build 1 (`docs/qa/testflight-2-4-build-1/`). Léelas primero; el procedimiento es el mismo, no lo reinventes.
- Es la **build 3** de 2.4. La build 2 se archivó el 13-dic sobre `903d6892e` más el commit de versión `cff135ef2e`. Lo que trae la 3 sale de `git log --first-parent 903d6892e..origin/2.4`: la mascota Yala IA (componente, Grupos, avisos y tutoriales, bienvenida, Live Activities y lo que haya entrado), el chip «Avisos» de la Bandeja, vaciar datos y volver a iCloud sin restos, pantallas honestas, importar y exportar, invitaciones de grupos y lo que el barrido arregló.
- **Lo barrido es lo que se sube.** Mientras corre el barrido y la subida, otras sesiones siguen mergeando lotes a 2.4.

## Qué se pide
1. **Base de la build.** El merge del PR del barrido en `origin/2.4` si ya entró; si no entró, el commit que midió el barrido más su rama. Lo que entró en `origin/2.4` después del commit medido y antes de esa base sale en el inventario como «entró sin barrer»: si es código de la app, corre sus pruebas filtradas y una pasada corta en simulador de lo que cambia; si algo cae, no subas (`BLOQUEANTE:` con la lista). Lo que entró después de la base no entra en la build 3: anótalo como «para la build 4». Haz la rama de versión desde esa base.
2. **Inventario.** `git fetch`. Tabla de los PR con base `2.4` desde el #1468 (número, título, estado, si su commit está en la base con `git merge-base --is-ancestor`) y las cards de 2.4 hechas desde la build 2 con su PR dentro. **No esperes** el CI ni el merge de ningún PR. Si una card done no tiene su PR en la base, márcala «no entra en la build 3». Los PR de solo documentos que sigan abiertos no frenan.
3. **Despliegues previos, solo lectura (ninguno lo haces tú).**
   - iCloud: `cktool export-schema` de Producción, contenedores `yala` y `yala.dev`, y `PersonalCloudKitSchemaParityTests`. Si un `@Model` cambió desde la build 2 y a Producción le falta un campo, `BLOQUEANTE:`: el esquema a Producción solo lo despliega Dan con autorización de Jürgen; tú no tocas los `.ckdb` ni el esquema.
   - Supabase: migraciones nuevas desde la build 2 (`git diff 903d6892e <base> -- '*.sql' qa/cloud gateway/migrations`) y el runbook (`docs/RUNBOOK-staging-ddl.md`). Si algo falta en Producción, `BLOQUEANTE:` con el nombre exacto y el comando: lo despliega Dan.
   - Worker del gateway: `manifestVersion` y `groupsManifestVersion` de `/config` frente a `capability_manifest.json` y `group_capability_manifest.json`. Si anuncia menos de lo que la app necesita, `BLOQUEANTE:` para Dan.
4. **Versión y build.** `MARKETING_VERSION` = 2.4. `CURRENT_PROJECT_VERSION` = el siguiente libre según `asc builds next-build-number --app 6758253109 --version 2.4 --platform IOS` (debería ser 3), igual en todos los bloques del `project.pbxproj`. Si App Store Connect no acepta el número, `BLOQUEANTE:` con lo visto, sin inventar otro.
5. **Archiva y sube** como la build 2: `asc xcode archive` con firma automática (`-allowProvisioningUpdates`), `scripts/asc-preflight.sh <ruta-al-.xcarchive>` antes de subir (si frena, no edites el script y no subas: `BLOQUEANTE:` con su salida), exporta y sube con `asc xcode export --wait`. Confirma con `plutil` versión y build en la app y en cada `.appex`, las extensiones dentro de `PlugIns/` y firmadas (`codesign --verify --deep --strict`), los dSYM en Sentry con commits (`com.jurgenschmidt.yala@2.4+3`), la distribución al grupo interno «Test interno» y que App Store Connect la procesó (`VALID`) sin avisos nuevos.
6. **Notas de prueba** en español neutro latinoamericano y en lenguaje de usuario en `docs/qa/testflight-2-4-build-3/notas-que-probar.txt`, con la forma de las de la build 2: qué trae frente a la build 2; qué probar primero (solo lo que el barrido dejó para Jürgen); hallazgos conocidos que no frenan. Pégalas en TestFlight como «Qué probar» (es-MX). La guía de novedades no se toca.
7. Inventario en `docs/qa/testflight-2-4-build-3/inventario.md`. Un PR contra `2.4` en **auto-merge** con versión, notas e inventario.

## Cómo se sabe que está bien
- 2.4 build 3 aparece procesada en TestFlight para el grupo interno, el preflight terminó en OK, las extensiones van firmadas y el cierre trae el número de build y la base archivada.
- La tabla del inventario muestra cada PR y card done de 2.4 desde la build 2 dentro o fuera de la build, o la subida no se hizo y hay un `BLOQUEANTE:` con lo que falta.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de la app. No despliegues gateway, web, conector, Supabase ni esquemas de iCloud. No publiques ni envíes a revisión de App Store.
- El iPhone 14 no se usa para probar con la cuenta real: solo confirma, si hace falta, que la build llega a TestFlight, sin actualizar TestFlight.
- Si la subida necesita algo que solo Jürgen o Dan pueden dar (credencial, clave, aprobación, un despliegue), pídelo con `BLOQUEANTE:`; no lo inventes. Accesos que falten: `preguntar-bot`.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (el esquema va solo a Development; un despliegue a producción solo lo hace Dan con autorización).
- iPhone 14 de QA (cuenta real de Jürgen con TestFlight): no modificar datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre); nada en Compartido ni en grupos; no cerrar sesión, no forzar restaurar, no desinstalar, reinstalar ni actualizar TestFlight; no conectar ni desconectar integraciones reales; ningún pago real.
- Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14: solo Debug-Dev. Nunca el iPhone 18 Pro Max personal de Jürgen.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Nada de producción, App Store Connect, despliegues de gateway, web o Supabase: si algo necesita despliegue, queda anotado para Dan en el cierre.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.

## Pruebas y dispositivos
- La máquina la asigna el coordinador. Un simulador como mucho y solo para las pruebas filtradas de lo que «entró sin barrer»: `xcodebuild build-for-testing -jobs 2` una sola vez sin simulador encendido y `test-without-building -only-testing:…`. Permiso para un segundo simulador (tope 2 en la Max, 1 en la Mini) o el iPhone 14 por DeviceMCP solo con Debug-Dev, si de verdad hace falta.
- Al arrancar y al cerrar: borra el DerivedData de esta sesión, el `.xcarchive` temporal y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores usados, sin preguntar.

## Entrega
- Artifact visual de Claude (no Markdown ni PDF) con versión y build, base archivada, la tabla del inventario, el estado de cada despliegue medido (y lo pendiente de Dan), qué probar primero y hallazgos conocidos. El cierre lo enlaza.
- Al empezar, crea `tickets/backlog/2026-12-15-subida-testflight-2-4-build-3.md` (card YAL-468, https://linear.app/yala-pe/issue/YAL-468); al cerrar, pásalo a `tickets/done/2026-12-15-subida-testflight-2-4-build-3.md`.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción más robusta y lo anotas. Ninguna sesión inventa diseño: lo que no esté decidido queda como propuesta en el artifact y en «Decidido sin consultar».
- Si algo de este encargo contradice un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, modo semi, «nadie contesta»)

- **¿Puede seguir la subida?** Sí: el informe del barrido lo dice, leído desde su rama (#1500, aún abierto y en auto-merge).
- **Base:** `8c9336bed`, la punta de la rama del barrido (commit medido `21d270b28` más sus tres arreglos). `origin/2.4` seguía
  en `21d270b28`, así que nada «entró sin barrer» y no hacen falta pruebas filtradas de eso.
- **Lo abierto** (#1486, #1492, #1493, #1494, #1496 a #1499) queda para la build 4.
- **Gate:** build de las dos schemes y pruebas de esquema y versión; la suite entera ya la corrió el barrido sobre este código
  y este PR solo cambia el número de build.
- **Notas:** dicen que la mascota no se puede apagar todavía, porque su interruptor (#1493) no entra.
