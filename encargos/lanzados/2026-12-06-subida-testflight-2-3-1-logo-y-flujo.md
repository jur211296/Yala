Yala
# Subida de Yala 2.3.1 a TestFlight con el logo y Flujo de caja dentro, si el barrido no dejó bloqueantes
---
card: tablero-subida-de-yala-2-3-1-a-testflight-con-el-n0zq
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-3-1-logo-y-flujo/, docs/guias/novedades-2-3/, tickets/backlog/2026-12-06-subida-testflight-2-3-1-logo-y-flujo.md, tickets/done/2026-12-06-subida-testflight-2-3-1-logo-y-flujo.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/barrido-qa-2-3-1-logo-y-flujo
---

Pedido de Jürgen (6-dic, 17:59 Lima): «mete un barrido y una subida a test flight». Esta es la subida, la segunda de las dos. Build de prueba para el grupo interno; no se envía a la tienda.

## Paso 0 — ¿la subida puede seguir?
Esta sesión arranca cuando cierra el barrido (`Yala/barrido-qa-2-3-1-logo-y-flujo`), pero el cierre de una sesión no dice que su resultado sea bueno.
1. Lee el cierre y el informe del barrido (`docs/qa/barrido-2-3-1-logo-y-flujo/`) y su línea «La subida final puede seguir: sí/no».
2. Si dice «no», si el barrido cerró con `BLOQUEANTE:`, o si no encuentras su informe ni su PR, **no subas**: checkpoint, card «Espera decisión» para Jürgen con el motivo en lenguaje de usuario y `BLOQUEANTE:` con lo que falta.
3. Si dice «sí», sigue.

## Contexto
- Receta: la de `encargos/lanzados/2026-12-06-subida-testflight-2-3-1-todo-dentro.md` (build 3, `docs/qa/testflight-2-3-1-final/`), la de `encargos/lanzados/2026-12-04-subida-testflight-2-3-1.md` (build 1) y la de la build 2 (`docs/qa/testflight-2-3-1-build-2/`). Léelas primero.
- Desde la build 3 entraron a 2.3.1: tirones 8, estabilidad, claridad en Salud financiera y pagos, Bandeja desde la notificación, Sentry sin costo de fluidez, Flujo de caja (el mes que no cuadra), el logo del catálogo en Modo Nube y lo que liste `git log` desde el commit de la subida de la build 3 (PR #1350).
- El inventario del 6-dic decía que no se subía por un campo de iCloud sin desplegar; eso se resolvió después (build 3 subió con `CD_InboxDraft.CD_chosenGroupID` en Producción). Vuélvelo a medir, no lo des por hecho.

## Qué se pide
1. **Inventario: que todo 2.3.1 esté dentro.** `git fetch`. Arma la tabla de todos los PR con base `2.3.1` desde el PR #1350 (mergeados, abiertos y cerrados sin merge: número, título, estado, si su commit está en `origin/2.3.1` con `git merge-base --is-ancestor`), las cards de la versión 2.3.1 (`tablero listar --proyecto Yala --version 2.3.1`; las done deben tener su PR dentro) y los encargos lanzados de 2.3.1 cuyo cierre dejó un PR. Si hay PR abiertos con el CI corriendo, espera con avance cada 3 min hasta 60 min. Si alguno sigue abierto, en rojo, en conflicto o trabado, o una card done no tiene su PR dentro, **no subas**: checkpoint y `BLOQUEANTE:` con la lista exacta (PR, qué le pasa).
2. **Despliegues previos (sin desplegar tú).** Todo en solo lectura:
   - iCloud: `cktool export-schema` de Producción, contenedores `yala` y `yala.dev`, y `PersonalCloudKitSchemaParityTests`: si a Producción le falta un campo del modelo, `BLOQUEANTE:`.
   - Supabase: la columna del logo (`qa/cloud/g41_01-remote.sh production state`; usa el número `g` que traiga el PR del logo) y las demás migraciones pendientes del runbook (`docs/RUNBOOK-staging-ddl.md`, secciones «PENDIENTE»). Si falta en Producción, `BLOQUEANTE:` con el nombre exacto y el comando: la despliega Dan antes de subir.
   - Worker del gateway: la versión del manifest que anuncia cada gateway frente al `manifest_version` de `capability_manifest.json` (por ejemplo con `npx wrangler deployments list` o `versions list`, solo lectura). Si el Worker anuncia menos que el repo, `BLOQUEANTE:`. Si no se puede medir con los accesos que ya hay, no lo asumas: dilo en el cierre y pregunta con `preguntar-bot`.
   - Ningún despliegue lo haces tú: ni Supabase, ni Worker, ni CloudKit, ni web.
3. **Versión y build.** `MARKETING_VERSION` sigue 2.3.1. `CURRENT_PROJECT_VERSION` = el siguiente número libre según `asc builds next-build-number --version 2.3.1` (debería ser 4), igual en todos los targets. Confirma con `asc` antes de archivar que App Store Connect lo acepta; si no, `BLOQUEANTE:` con lo visto, sin inventar otro número.
4. Archiva y sube con firma en la nube y la clave `.p8`, como las builds 1 a 3. Corre `scripts/asc-preflight.sh <ruta-al-.xcarchive>` antes de subir; si frena, no edites el script y no subas: `BLOQUEANTE:` con su salida. Confirma con `plutil` versión y build en la app y en cada `.appex`, la extensión `YalaNotificacionSinDuplicar` dentro de `PlugIns/` y firmada (`codesign --verify --deep --strict`), dSYM a Sentry con commits, distribución al grupo interno con el iPhone 14 como tester, y que App Store Connect la procesó sin avisos.
5. Notas de prueba en español neutro latinoamericano y en lenguaje de usuario en `docs/qa/testflight-2-3-1-logo-y-flujo/`: qué trae frente a la build 3 y, resumido, frente a la 2.3; qué probar primero (solo lo que el barrido dejó para Jürgen, incluido el cruce del logo entre dos dispositivos si el despliegue ya está); hallazgos conocidos que no frenan. Pégalas en TestFlight como «Qué probar». Pon al día la guía de novedades en `docs/guias/novedades-2-3/` conservando los ids.
6. Un PR contra `2.3.1` en auto-merge con versión, notas, guía y ticket; cierra sin esperar el CI.
7. Entrega: artifact visual de Claude con versión y build, la tabla del inventario (todo dentro, o qué faltó y por qué), el estado de cada despliegue medido, qué probar primero y hallazgos conocidos.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de la app. No despliegues gateway, web, conector, Supabase ni esquemas de iCloud. No publiques ni envíes a revisión de App Store.
- **iPhone 14:** no lo uses para probar con la cuenta real ni toques sus datos; solo confirma que la build llega a TestFlight. No actualices TestFlight en el iPhone 14 (eso es de la sesión de verificación). Nunca cierres sesión, fuerces restaurar, desinstales ni reinstales TestFlight. El teléfono personal de Jürgen no se usa.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala.

## Cómo se sabe que está bien
- La 2.3.1 nueva aparece procesada en TestFlight para el grupo interno, el preflight terminó en OK, la extensión va firmada y el cierre trae el número.
- La tabla del inventario muestra cada PR y cada card done de 2.3.1 dentro de la build, o la subida no se hizo y hay un `BLOQUEANTE:` con lo que falta.

## Reglas de siempre
- Máquina: Mini (tiene `asc` y la firma). Un solo simulador como mucho y solo si hace falta; pipeline serial: `xcodebuild -jobs 2` sin simulador booteado. Al lanzar y al cerrar, borra el DerivedData de esta sesión, el archivo `.xcarchive` temporal y las cachés de XcodeBuildMCP de worktrees que ya no existen; quita tu worktree tras el merge. No lo preguntes.
- Toma el turno de merge con `turno_merge.py`. Accesos que falten: `preguntar-bot`; no inventes credenciales.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo o «Nada»).

## Paso 0 (resuelto por la sesión, 6-dic 21:15 Lima, modo nocturno)

- Barrido: PR #1360 abierto con auto-merge; su informe dice «La subida final puede seguir: sí», sin `BLOQUEANTE:`. Sigue.
- Despliegues: falta `scheduled_payments.brand_logo_id` en Producción y los gateways anuncian v13 frente a v14 del repo.
  El encargo lo define como `BLOQUEANTE:` → **no se sube**. Modo nocturno: checkpoint con card «Espera decisión», sin merge.
- No se espera el CI del barrido: con la subida frenada no cambia nada.
- No se cambia `CURRENT_PROJECT_VERSION` (sin subida, quedaría un número reservado sin build).
- `PersonalCloudKitSchemaParityTests` no se corre: ningún modelo cambió desde la build 3 y no hay subida.
