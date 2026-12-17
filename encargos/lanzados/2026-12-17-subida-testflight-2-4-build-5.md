Yala
# Subir Yala 2.4 (5) a TestFlight con todo lo desarrollado dentro
---
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-4-build-5/, tickets/backlog/2026-12-16-subida-testflight-2-4-build-5.md, tickets/done/2026-12-16-subida-testflight-2-4-build-5.md
depende: Yala/barrido-qa-2-4-build-5
cierre: cierra-sola
esfuerzo: medium
card: YAL-525
escrito: 2026-12-16
---

Escrito: 2026-12-16 20:15 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen lo pidió el 16-dic a las 20:11 (Lima), en chat: «pero si te dije que queria que entre todo. Encola un barrido y luego un testflight que arregle todo lo que tenga que arreglar y espere todo lo que deba esperar pero quiero despertar y tener un build 5 con TODO lo desarrollado dentro.» Build para el grupo interno; no se envía a la tienda. Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar» (salvo lo que gaste dinero: no gastar). card YAL-525, https://linear.app/yala-pe/issue/YAL-525.

Esta sesión arranca en la cola después del barrido (Yala/barrido-qa-2-4-build-5, card YAL-524), que destraba y mergea todos los PR de 2.4 y deja su informe en docs/qa/barrido-2-4-build-5/informe.md con la línea «La subida puede seguir: sí/no». Léelo primero.

## EXCEPCIÓN EXPRESA DE JÜRGEN A LA REGLA DE NO ESPERAR CI NI MERGE
Las reglas de siempre dicen «nunca esperes el CI ni el merge de otro PR». Para esta sesión Jürgen ordenó lo contrario: arregla lo que tenga que arreglar y espera lo que deba esperar, para que el build 5 lleve TODO lo desarrollado de 2.4. Esta orden manda sobre el pie de reglas genérico.

## Paso 0 · ¿todo está adentro de origin/2.4?
1. git fetch. Lista gh pr list -R jur211296/Yala --state open --base 2.4 y, para cada PR desarrollado de 2.4, comprueba que su commit de merge está dentro de origin/2.4 (gh pr view <n> --json state,mergeCommit y git merge-base --is-ancestor). Debe estar adentro: las cuatro piezas de la mascota que faltaban del build 4 (#1492, #1493, #1494, #1496), la Bandeja (#1486, #1498), #1510, #1511 (opción B), #1513, #1514, #1516, #1519, #1520, los PR de las sesiones cierre-privado, monto-cursor (partes 1 y 2) y pr-sin-trabas, y el PR del barrido (YAL-524).
2. Si alguno sigue abierto, en conflicto o esperando CI: arréglalo y ESPERA a que entre a origin/2.4 antes de archivar (resuelve el conflicto en la rama del PR, haz merge de origin/2.4 si hace falta, arregla lo real, gh pr checks <n> --watch, y mergea). Mismo método que la fase A del barrido. Tope: 3 rondas de arreglo por PR y 90 min sin avance para marcarlo atascado; tope total del paso 0, 4 h.
3. Solo si un PR de verdad no se puede salvar (fallo real que pide decisión de producto o de diseño, y el barrido ya lo dejó con card «Espera decisión»), sube igual con todo lo demás y deja en las notas de TestFlight, en el inventario y en el cierre exactamente qué pieza no viene y por qué. Es el último recurso: Jürgen quiere TODO adentro.
4. Si el informe del barrido dice «La subida puede seguir: no» por un BLOQUEANTE: real (esquema o despliegue pendiente de Dan, hallazgo grave no resuelto), no subas: checkpoint recuperable, card «Espera decisión» para Jürgen en lenguaje de usuario con el motivo, y cierre sin subir. Un despliegue pendiente de Dan lo mides tú en el paso 3 de abajo.
5. Anota en el inventario la tabla completa (PR, título, estado, commit de merge, si está en la base archivada).

## Contexto
- Receta: la de la subida de la build 4 de 2.4 (docs/qa/testflight-2-4-build-4/inventario.md y notas-que-probar.txt, PR #1516) y las builds 1 a 3 (docs/qa/testflight-2-4-build-N/). Si el PR #1516 aún no está en la base al leerlo, ya lo mergeó el paso 0. El procedimiento es el mismo, no lo reinventes.
- Es la build 5 de 2.4. Lo que trae sale de git log --first-parent <base-build-4>..origin/2.4: sobre todo las cuatro piezas de la mascota que faltaban (chat, vacíos y errores, presupuestos y Yala Pro, íconos de ayuda del resto), el aviso que abre la Bandeja y guardar como transferencia, el monto sin perder teclas, grupos (buscar e invitar por correo), Volver a Pro y lo que haya entrado.

## Qué se pide
1. Base de la build: origin/2.4 al terminar el paso 0, con todo adentro. Haz la rama de versión desde esa base. Si entra algo después, anótalo «para la build 6».
2. Inventario: tabla de los PR con base 2.4 desde el #1486 (número, título, estado, si su commit está en la base) y las cards de 2.4 hechas desde la build 4 con su PR dentro. Si una card done no tiene su PR en la base, márcala «no entra en la build 5» con el motivo.
3. Despliegues previos, solo lectura (ninguno lo haces tú). iCloud: cktool export-schema de Producción, contenedores yala y yala.dev, y PersonalCloudKitSchemaParityTests; si un @Model cambió desde la build 4 y a Producción le falta un campo, BLOQUEANTE: (lo despliega Dan con autorización de Jürgen). Supabase: migraciones nuevas desde la build 4 (git diff <base-build-4> <base> -- '*.sql' qa/cloud gateway/migrations) y docs/RUNBOOK-staging-ddl.md; si falta algo en Producción, BLOQUEANTE: con el nombre exacto y el comando. Worker del gateway: manifestVersion y groupsManifestVersion de /config frente a capability_manifest.json y group_capability_manifest.json; si anuncia menos de lo que la app necesita, BLOQUEANTE: para Dan. Nada se despliega aquí.
4. Versión y build. MARKETING_VERSION = 2.4. CURRENT_PROJECT_VERSION = el siguiente libre según asc builds next-build-number --app 6758253109 --version 2.4 --platform IOS (debería ser 5), igual en todos los bloques del project.pbxproj. Si App Store Connect no acepta el número, BLOQUEANTE: con lo visto, sin inventar otro.
5. Archiva y sube como la build 4: asc xcode archive con firma automática (-allowProvisioningUpdates), bash scripts/asc-preflight.sh <ruta-al-.xcarchive> antes de subir (si frena, no edites el script y no subas: BLOQUEANTE: con su salida), exporta y sube con asc xcode export --wait. Confirma con plutil versión y build en la app y en cada .appex, las extensiones dentro de PlugIns/ y firmadas (codesign --verify --deep --strict), los dSYM en Sentry con commits (com.jurgenschmidt.yala@2.4+5), la distribución al grupo interno «Test interno» y que App Store Connect la procesó (VALID) sin avisos nuevos.
6. Notas de prueba en español neutro latinoamericano y en lenguaje de usuario en docs/qa/testflight-2-4-build-5/notas-que-probar.txt, con la forma de las de la build 4: qué trae frente a la build 4 (la mascota completa en sus 11 lugares primero); qué probar primero; qué pieza no viene, si alguna; hallazgos conocidos que no frenan. Pégalas en TestFlight como «Qué probar» (es-MX). La guía de novedades no se toca.
7. Inventario en docs/qa/testflight-2-4-build-5/inventario.md. Un PR contra 2.4 con versión, notas e inventario. Esta sesión espera el CI y el merge de ese PR (ver la excepción) y cierra cuando figura MERGED.

## Cómo se sabe que está bien
- 2.4 build 5 aparece procesada en TestFlight para el grupo interno con todo lo desarrollado de 2.4 dentro, el preflight terminó en OK, las extensiones van firmadas y el cierre trae el número de build, la base archivada y la tabla de PR con cada commit de merge dentro de la base.
- O la subida no se hizo por un BLOQUEANTE: real, con checkpoint y card en «Espera decisión» que lo explica. Si una pieza quedó fuera por el punto 3 del paso 0, el cierre y las notas lo dicen sin rodeos.

## Qué NO hay que tocar
- Fuera de toca: solo lo que haga falta para destrabar un PR (su propia rama, con un commit en esa rama, nunca un force-push que pierda commits ajenos) y los arreglos del punto de QA; cada ampliación puntual va anotada en el cierre y en el cuerpo del PR.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (el esquema va solo a Development; un despliegue a producción solo lo hace Dan con autorización). No despliegues gateway, web, conector ni Supabase.
- Gasto: nada fuera del plan de Claude. Ni API de pago ni créditos de uso aparte del plan, ni /eval-builder, ni ninguna herramienta que cobre aparte. Si un menú de sesión puede gastar dinero, no elijas la recomendada: elige no gastar y anótalo en «Decidido sin consultar».
- iPhone 14 de QA (cuenta real de Jürgen con TestFlight): no modificar datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre); nada en Compartido ni en grupos; no cerrar sesión, no forzar restaurar, no desinstalar, reinstalar ni actualizar TestFlight; no conectar ni desconectar integraciones reales; ningún pago real.
- Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14: solo Debug-Dev. Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros.

## Pruebas y dispositivos
- La máquina la asigna el coordinador. Un simulador como mucho y solo para una pasada corta si el barrido dejó dudas: xcodebuild build-for-testing -jobs 2 una sola vez sin simulador encendido y test-without-building -only-testing:… Permiso para un segundo simulador (tope 2 en la Max, 1 en la Mini) o el iPhone 14 por DeviceMCP solo con Debug-Dev, si de verdad hace falta. El iPhone 14 no se usa con la cuenta real salvo, en solo lectura, para confirmar que la build llega a TestFlight, sin actualizar TestFlight.
- Al arrancar y al cerrar: borra el DerivedData de esta sesión, el .xcarchive temporal y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores usados, sin preguntar.

## Entrega
- Artifact visual de Claude (no Markdown ni PDF) con versión y build, base archivada, la tabla de PR con su commit de merge, el inventario, el estado de cada despliegue medido (y lo pendiente de Dan), qué probar primero y hallazgos conocidos. El cierre lo enlaza.
- Al empezar, crea tickets/backlog/2026-12-16-subida-testflight-2-4-build-5.md (card YAL-525, https://linear.app/yala-pe/issue/YAL-525); al cerrar, pásalo a tickets/done/2026-12-16-subida-testflight-2-4-build-5.md.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción más robusta y lo anotas. Ninguna sesión inventa diseño.
- Si algo de este encargo contradice un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con turno_merge.py. Aquí SÍ esperas el CI y el merge (ver la excepción).
- Commits y PR sin firma de IA.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los .ckdb sin commitear de ~/Yala.
- Termina con /cerrar-total (salvo el caso del punto 4 del paso 0, en que no se sube: ahí checkpoint y «Espera decisión»).

## Paso 0 — decisiones (resueltas en autónomo, modo nocturno, «nadie contesta»)

- **¿Puede seguir la subida?** Sí: lo dice el informe del barrido, y los 57 PR del #1486 al #1542 están dentro de la base.
- **Base:** `c13627fa3`, la punta de `origin/2.4` al empezar. Un PR que solo toca la web (#1543) se abrió después y no cambia la app.
- **Invitar por correo (opción B):** no está construida; #1511 solo trae la búsqueda. Construirla es una función nueva con servidor,
  fuera de este encargo. Las notas lo dicen.
- **Dos migraciones de la web** (`web4_01`, `web5_01`) son de Dan y no se sabe si están en Producción. No frenan: la app no las usa y
  la web funciona sin ellas. Van anotadas, sin `BLOQUEANTE:`.
- **`Secrets.xcconfig` de la Max pisado con la plantilla:** se archiva con una copia propia del worktree y la línea de Sentry de la
  Mini. El del árbol principal no se toca.
- **Gate:** build de las dos schemes y pruebas de esquema. La suite entera ya la corrió el barrido sobre este código, y este PR solo
  cambia el número de build.
- **Pase de estrés:** no aplica; esta sesión no cambia la interfaz y el barrido miró lo nuevo en SE, XXL y modo oscuro.
