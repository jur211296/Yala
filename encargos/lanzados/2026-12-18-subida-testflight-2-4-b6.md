Yala
# Subir Yala 2.4 build 6 a TestFlight con todo lo desarrollado
---
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-4-build-6/, tickets/done/subida-testflight-2-4-b6.md
depende: Yala/barrido-qa-2-4-pre-build6
cierre: cierra-sola
esfuerzo: high
card: YAL-612
escrito: 2026-12-18
---

Escrito: 2026-12-18 19:10 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de trabajar.

Jürgen confirmó con 👍 el 18-dic a las 19:03 (Lima), en el chat de Frank (decisión t2474u, recibo 01MA5STWFAMXA0J45XPTR53TZY), encolar al final de la cola la cadena de cierre de Yala 2.4: 1) destrabe de los PR abiertos (Yala/destrabe-prs-abiertos-pre-build6, card YAL-610), 2) barrido QA de 2.4 (Yala/barrido-qa-2-4-pre-build6, card YAL-611) y 3) esta subida a TestFlight 2.4 build 6, que espera a que cierre el barrido. Jürgen quiere la build 6 con todo lo desarrollado de 2.4 dentro. Build para el grupo interno; no se envía a la tienda. Card: YAL-612, https://linear.app/yala-pe/issue/YAL-612/subir-yala-24-build-6-a-testflight-con-todo-lo-desarrollado. Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar» (salvo lo que gaste dinero: no gastar).

## Contexto
- Receta: la de la subida de la build 5 de 2.4 (PR #1545, docs/qa/testflight-2-4-build-5/inventario.md y notas-que-probar.txt, ticket tickets/done/2026-12-16-subida-testflight-2-4-build-5.md, encargo encargos/lanzados/2026-12-17-subida-testflight-2-4-build-5.md) y el runbook del repo (docs/RELEASE-CHECKLIST-2.1.md). El procedimiento es el mismo, no lo reinventes.
- El barrido anterior dejó su nota en tickets/done/barrido-qa-2-4-pre-build6.md con la línea «La subida puede seguir: sí/no». Léela primero. El destrabe dejó la suya en tickets/done/destrabe-prs-abiertos-pre-build6.md.
- #1584 añadió a scripts/asc-preflight.sh el chequeo de SENTRY_DSN (vacío, sin sustituir, cortado o sin @ → salida 1) para que la subida se frene si la build sale sin Sentry. Si #1584 no está en origin/2.4 al arrancar, comprueba Sentry a mano con el mismo criterio, sin imprimir el valor.

## Paso 0 · ¿se puede subir?
1. git fetch. Si el barrido dice «La subida puede seguir: no» o dejó un BLOQUEANTE: crítico sin resolver, detente y repórtalo como BLOQUEANTE: sin subir una build rota: checkpoint recuperable y card para Jürgen en lenguaje de usuario con el motivo.
2. gh pr list -R jur211296/Yala --state open --base 2.4. Si queda algún PR de 2.4 abierto con CI en marcha y auto-merge, o verde sin merge, termina de meterlo (auto-merge, o gh pr merge si ya está limpio) antes de archivar; si está en rojo, clasifícalo (falso: re-run; real: arreglo chico en su rama). Si un PR quedó fuera con motivo, súbelo igual con todo lo demás y deja en las notas, el inventario y el cierre qué pieza no viene y por qué.
3. Comprueba que la build lleva Sentry activo: SENTRY_DSN con valor válido en la configuración de la máquina donde archivas (sin imprimirlo), y después del archivado el chequeo de scripts/asc-preflight.sh en OK y los dSYM subidos a Sentry. Si la build saldría sin Sentry, no subas: BLOQUEANTE:.
4. Compila limpio desde origin/2.4 (Release, scheme Yala).

## Qué se pide
1. Base de la build: origin/2.4 al terminar el paso 0. Haz la rama de versión desde esa base.
2. Inventario en docs/qa/testflight-2-4-build-6/inventario.md: tabla de los PR con base 2.4 desde el merge de #1545 (número, título, estado, commit de merge, si está en la base archivada) y las cards de 2.4 hechas desde la build 5.
3. Despliegues previos, solo lectura (ninguno lo haces tú): iCloud (cktool export-schema de Producción, contenedores yala y yala.dev, y las pruebas de paridad de esquema), Supabase (migraciones nuevas desde la build 5, incluida webapp/supabase/web8_02_cuotas_adelanto.sql del adelanto de cuotas, y docs/RUNBOOK-staging-ddl.md) y el Worker del gateway (/config frente a los manifiestos). Si falta algo en Producción que la app necesita, BLOQUEANTE: con el nombre exacto; lo que solo usa la web y no frena la app va anotado para Dan.
4. Versión y build: MARKETING_VERSION = 2.4. CURRENT_PROJECT_VERSION = el siguiente libre según asc builds next-build-number --app 6758253109 --version 2.4 --platform IOS (debería ser 6), igual en todos los bloques del project.pbxproj.
5. Archiva y sube como la build 5: asc xcode archive con firma automática (-allowProvisioningUpdates), bash scripts/asc-preflight.sh <ruta-al-.xcarchive> antes de subir (si frena, no edites el script y no subas: BLOQUEANTE: con su salida), exporta y sube con asc xcode export --wait. Confirma con plutil versión y build en la app y en cada .appex, las extensiones dentro de PlugIns/ y firmadas (codesign --verify --deep --strict), los dSYM en Sentry con commits (com.jurgenschmidt.yala@2.4+6), la distribución al grupo interno «Test interno» y que App Store Connect la procesó (VALID) sin avisos nuevos.
6. Notas de prueba en español neutro latinoamericano y en lenguaje de usuario en docs/qa/testflight-2-4-build-6/notas-que-probar.txt, con la forma de las de la build 5: qué trae frente a la build 5, qué probar primero, qué pieza no viene si alguna, hallazgos conocidos que no frenan. Pégalas en TestFlight como «Qué probar» (es-MX).
7. Registro en tickets/done/subida-testflight-2-4-b6.md. Un PR contra 2.4 con versión, notas, inventario y registro.

## Cómo se sabe que está bien
- 2.4 build 6 aparece procesada en TestFlight para el grupo interno, con Sentry activo, el preflight en OK, las extensiones firmadas, y el cierre trae el número de build, la base archivada y la tabla de PR.
- O la subida no se hizo por un BLOQUEANTE: real, explicado para Jürgen.

## Qué NO hay que tocar
- Fuera de toca: solo lo mínimo que tocó el PR #1545 y lo que haga falta para meter un PR abierto (su propia rama, sin force-push que pierda commits ajenos). Mantén toca en 15 rutas o menos; cada ampliación puntual va anotada en el cierre y en el cuerpo del PR.
- No enviar a la tienda. No despliegues gateway, web, conector ni Supabase; nada en el esquema de iCloud de producción (solo Development; a producción solo Dan con autorización).
- Datos reales de Jürgen: no se tocan. En el iPhone 14 de QA solo Debug-Dev, nunca cerrar sesión ni desinstalar, reinstalar o actualizar TestFlight; nunca el iPhone personal de Jürgen. Yala Dev solo con test@yala-app.pe.
- Los .ckdb sin commitear de ~/Yala no se tocan.
- Gasto: nada fuera del plan de Claude.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros.

## Pruebas y dispositivos
- Un simulador como mucho y solo para una pasada corta si el barrido dejó dudas. Permiso para un segundo simulador (tope 2 en la Max, 1 en la Mini) o el iPhone 14 por DeviceMCP solo con Debug-Dev, si de verdad hace falta.
- Al arrancar y al cerrar: borra el DerivedData de esta sesión, el .xcarchive temporal y las cachés de XcodeBuildMCP de worktrees que ya no existen; apaga y borra los simuladores usados, sin preguntar.

## Entrega
- Artifact visual de Claude (no Markdown ni PDF) con versión y build, base archivada, tabla de PR, inventario, estado de Sentry, despliegues medidos, qué probar primero y hallazgos conocidos. El cierre lo enlaza.
- Registro en tickets/done/subida-testflight-2-4-b6.md.

## Reglas de la sesión
- Rama base 2.4. Un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con turno_merge.py. Auto-merge sin esperar CI.
- Commits y PR sin firma de IA.
- Tope de 5 compactaciones: si llegas, cierra lo estable y deja la continuación en una card nueva en «lista para lanzar».
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.
