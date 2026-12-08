Yala
# Subida del TestFlight definitivo de Yala 2.3.1, si el barrido final no dejó bloqueantes
---
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-3-1-definitiva/, tickets/backlog/2026-12-07-subida-testflight-2-3-1-definitiva.md, tickets/done/2026-12-07-subida-testflight-2-3-1-definitiva.md
esfuerzo: medium
cierre: cierra-sola
card: tablero-testflight-definitivo-de-yala-2-3-1-tras-7uq5
depende: Yala/barrido-qa-2-3-1-final
---

Pedido de Jürgen (7-dic, 09:16 Lima): «dejame un ultimo barrido profundo, el testflight definitivo». Esta es la subida, la segunda de las dos. Es la build definitiva de 2.3.1 para el grupo interno; no se envía a la tienda.

## Paso 0 · ¿la subida puede seguir?
Esta sesión arranca cuando cierra el barrido (`Yala/barrido-qa-2-3-1-final`), pero el cierre de una sesión no dice que su resultado sea bueno.
1. Lee el cierre y el informe del barrido (`docs/qa/barrido-2-3-1-final/`) y su línea «La subida final puede seguir: sí/no».
2. Si dice «no», si el barrido cerró con `BLOQUEANTE:`, o si no encuentras su informe ni su PR, **no subas**: checkpoint, card «Espera decisión» para Jürgen con el motivo en lenguaje de usuario y `BLOQUEANTE:` con lo que falta.
3. Si dice «sí», sigue.

## Contexto
- Receta: la de la build 4 (`docs/qa/testflight-2-3-1-logo-y-flujo/` y `encargos/lanzados/2026-12-06-subida-testflight-2-3-1-logo-y-flujo.md`) y la de la build 3 (`docs/qa/testflight-2-3-1-final/`). Léelas primero.
- Desde la build 4 entraron a 2.3.1: pruebas inestables del CI, CI y registro, web y textos, flujo de caja opción A (la partida nombra su motivo), pulido (saldo inicial, chip de categorías, ícono de Combustible, textos sin uso) y cierre de sesión sin congelarse ni esperar sin tope, más lo que liste `git log` desde el PR #1364.
- Cinco cards de 2.3.1 quedan a propósito para la rama siguiente (medición del CI y cuarentena del 8-dic, las tres pruebas inestables que se cierran el 17-dic, y quitar los merge drivers). No frenan la subida: en el inventario márcalas como «pasa a la rama siguiente».

## Qué se pide
1. **Inventario: que todo 2.3.1 esté dentro.** `git fetch`. Tabla de todos los PR con base `2.3.1` desde el PR #1364 (mergeados, abiertos y cerrados sin merge: número, título, estado, si su commit está en `origin/2.3.1` con `git merge-base --is-ancestor`), las cards de la versión 2.3.1 (las done deben tener su PR dentro) y los encargos lanzados de 2.3.1 cuyo cierre dejó un PR. Si hay PR abiertos con el CI corriendo, espera con avance cada 3 min hasta 60 min. Si alguno sigue abierto, en rojo, en conflicto o trabado, o una card done no tiene su PR dentro, **no subas**: checkpoint y `BLOQUEANTE:` con la lista exacta.
2. **Despliegues previos (sin desplegar tú).** Todo en solo lectura:
   - iCloud: `cktool export-schema` de Producción, contenedores `yala` y `yala.dev`, y `PersonalCloudKitSchemaParityTests`: si a Producción le falta un campo del modelo, `BLOQUEANTE:`.
   - Supabase: las migraciones pendientes del runbook (`docs/RUNBOOK-staging-ddl.md`, secciones «PENDIENTE») y las columnas que traigan los PR del inventario. Si falta algo en Producción, `BLOQUEANTE:` con el nombre exacto y el comando: lo despliega Dan antes de subir.
   - Worker del gateway: la versión del manifest que anuncia cada gateway frente al `manifest_version` de `capability_manifest.json` (solo lectura). Si el Worker anuncia menos que el repo, `BLOQUEANTE:`. Si no se puede medir con los accesos que ya hay, no lo asumas: dilo en el cierre y pregunta con `preguntar-bot`.
   - Ningún despliegue lo haces tú.
3. **Versión y build.** `MARKETING_VERSION` sigue 2.3.1. `CURRENT_PROJECT_VERSION` = el siguiente número libre según `asc builds next-build-number --version 2.3.1` (debería ser 5), igual en todos los targets. Si App Store Connect no lo acepta, `BLOQUEANTE:` con lo visto, sin inventar otro número.
4. Archiva y sube con firma en la nube y la clave `.p8`, como las builds 1 a 4. Corre `scripts/asc-preflight.sh <ruta-al-.xcarchive>` antes de subir; si frena, no edites el script y no subas: `BLOQUEANTE:` con su salida. Confirma con `plutil` versión y build en la app y en cada `.appex`, la extensión `YalaNotificacionSinDuplicar` dentro de `PlugIns/` y firmada (`codesign --verify --deep --strict`), dSYM a Sentry con commits, distribución al grupo interno con el iPhone 14 como tester, y que App Store Connect la procesó sin avisos.
5. **Notas de prueba** en español neutro latinoamericano y en lenguaje de usuario en `docs/qa/testflight-2-3-1-definitiva/`: qué trae frente a la build 4 y, resumido, frente a la 2.3 publicada; qué probar primero (solo lo que el barrido dejó para Jürgen); hallazgos conocidos que no frenan. Pégalas en TestFlight como «Qué probar». **La guía de novedades no se toca** (Jürgen no la autorizó).
6. Un PR contra `2.3.1` en auto-merge con versión, notas y ticket; cierra sin esperar el CI.
7. **Entrega**: artifact visual de Claude con versión y build, la tabla del inventario (todo dentro, o qué faltó y por qué), el estado de cada despliegue medido, qué probar primero y hallazgos conocidos.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de la app. No despliegues gateway, web, conector, Supabase ni esquemas de iCloud. No publiques ni envíes a revisión de App Store.
- **iPhone 14:** no lo uses para probar con la cuenta real ni toques sus datos; solo confirma que la build llega a TestFlight. No actualices TestFlight en el iPhone 14 (eso es de la sesión de verificación). Nunca cierres sesión, fuerces restaurar, desinstales ni reinstales TestFlight. El teléfono personal de Jürgen no se usa.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala.

## Cómo se sabe que está bien
- La 2.3.1 nueva aparece procesada en TestFlight para el grupo interno, el preflight terminó en OK, la extensión va firmada y el cierre trae el número.
- La tabla del inventario muestra cada PR y cada card done de 2.3.1 dentro de la build, o la subida no se hizo y hay un `BLOQUEANTE:` con lo que falta.

## Reglas de siempre
- La máquina la asigna el coordinador (las dos tienen `asc` y la clave). Un solo simulador como mucho y solo si hace falta; pipeline serial: `xcodebuild -jobs 2` sin simulador booteado. Al lanzar y al cerrar, borra el DerivedData de esta sesión, el `.xcarchive` temporal y las cachés de XcodeBuildMCP de worktrees que ya no existen; quita tu worktree tras el merge. No lo preguntes. Si en esa máquina falta la firma o la clave, `preguntar-bot` con lo visto; no inventes credenciales.
- Toma el turno de merge con `turno_merge.py`. Accesos que falten: `preguntar-bot`.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo o «Nada»).

## Paso 0 (resuelto por la sesión, 7-dic 18:56 Lima)

- ¿La subida puede seguir? Sí: `docs/qa/barrido-2-3-1-final/informe.md` lo dice y su PR (#1375) está mergeado.
- PR abierto con CI en marcha: el del aviso del banco (#1372), con la tanda 1 cancelada por falta de máquina de GitHub.
  Decidido: relanzarla (no es rojo de código) y archivar solo cuando entre. Entró a las 19:22.
- Ficheros: `project.pbxproj` (build 5), `docs/qa/testflight-2-3-1-definitiva/` y el ticket en `tickets/done/`.
- La guía de novedades no se toca (el encargo no lo autoriza).
- Pase de estrés: no aplica, la subida no cambia la interfaz.
