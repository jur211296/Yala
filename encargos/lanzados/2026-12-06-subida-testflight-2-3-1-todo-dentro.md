Yala
# Subida final de Yala 2.3.1 a TestFlight comprobando que todo 2.3.1 está dentro con sus PR
---
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-3-1-final/, docs/guias/novedades-2-3/, tickets/backlog/2026-12-05-subida-testflight-2-3-1-todo-dentro.md, tickets/done/2026-12-05-subida-testflight-2-3-1-todo-dentro.md, encargos/lanzados/2026-12-05-subida-testflight-2-3-1-todo-dentro.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/barrido-qa-2-3-1-tras-tirones
card: tablero-subida-final-de-2-3-1-a-testflight-con-t-0ixs
---

Pedido de Jürgen (5-dic, 17:48 Lima): después de la verificación de los tirones, un barrido de QA y una subida a TestFlight, y «esa subida, que revise que todo 2.3.1 esté dentro con sus PR». Esta es la subida. Build de prueba para el grupo interno; no se envía a la tienda.

## Contexto
- Receta: la de `encargos/lanzados/2026-12-04-subida-testflight-2-3-1.md` (build 1, `docs/qa/testflight-2-3-1-build-1/`) y la de la build 2 que subió `Yala/tirones-2-3-1-verificar-en-testflight` (`docs/qa/testflight-2-3-1-build-2/`). Lee los dos cierres.
- Lee el cierre del barrido (`Yala/barrido-qa-2-3-1-tras-tirones`, `docs/qa/barrido-2-3-1-tras-tirones/`) y su línea «La subida final puede seguir».

## Qué se pide
1. **Inventario: que todo 2.3.1 esté dentro.** `git fetch`. Arma la tabla completa:
   - Todos los PR con base `2.3.1` (mergeados, abiertos y cerrados sin merge) desde que 2.3 salió: número, título, estado, y si su commit está en `origin/2.3.1` (`git merge-base --is-ancestor`).
   - Todas las cards de la versión 2.3.1 del tablero (`tablero listar --proyecto Yala --version 2.3.1`): las done deben tener su PR mergeado y dentro; las que no estén done, di en qué estado quedan y si su trabajo ya está dentro.
   - Los encargos lanzados de 2.3.1 en `encargos/lanzados/` cuyo cierre dejó un PR: que ese PR esté dentro.
   Si hay PR abiertos con el CI corriendo, espera con avance cada 3 min hasta 60 min. Si alguno sigue abierto, en rojo, en conflicto o trabado, o si una card done no tiene su PR dentro, **no subas**: deja checkpoint y escribe `BLOQUEANTE:` con la lista exacta (PR, qué le pasa) para que Frank lance un destrabe aparte. Un PR cerrado sin merge a propósito (reemplazado por otro) no frena: dilo con el PR que lo reemplaza.
2. Si el barrido dice que la subida no puede seguir por un hallazgo grave, no subas: checkpoint y card «Espera decisión» para Jürgen con el motivo en lenguaje de usuario.
3. **Versión y build.** `MARKETING_VERSION` sigue 2.3.1. `CURRENT_PROJECT_VERSION` = el siguiente número libre de 2.3.1 según `asc builds next-build-number --version 2.3.1` (debería ser 3), igual en todos los targets. Confirma con `asc` antes de archivar que App Store Connect lo acepta; si no, `BLOQUEANTE:` con lo visto, sin inventar otro número.
4. `cktool` en solo lectura y `PersonalCloudKitSchemaParityTests`: si a Producción le falta un campo del modelo, no lo despliegues: `BLOQUEANTE:` (los despliegues de esquema los hace Dan).
5. Archiva y sube con firma en la nube y la clave `.p8`, como las builds 1 y 2. Corre `scripts/asc-preflight.sh <ruta-al-.xcarchive>` antes de subir; si frena, no edites el script y no subas: `BLOQUEANTE:` con su salida. Confirma con `plutil` versión y build en la app y en cada `.appex`, la extensión `YalaNotificacionSinDuplicar` dentro de `PlugIns/` y firmada (`codesign --verify --deep --strict`), dSYM a Sentry con commits, distribución al grupo interno con el iPhone 14 como tester, y que App Store Connect la procesó sin avisos.
6. Notas de prueba en español neutro latinoamericano y en lenguaje de usuario en `docs/qa/testflight-2-3-1-final/`: qué trae frente a la build 2 y, resumido, frente a la 2.3; qué probar primero (solo lo que el barrido dejó para Jürgen); hallazgos conocidos que no frenan. Pégalas en TestFlight como «Qué probar». Pon al día la guía de novedades conservando los ids.
7. Un PR contra `2.3.1` en auto-merge con versión, notas, guía y ticket; cierra sin esperar el CI.
8. Entrega: artifact visual de Claude con versión y build, la tabla del inventario (todo dentro, o qué faltó y por qué), qué probar primero y hallazgos conocidos.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de la app. No despliegues gateway, web, conector ni esquemas de iCloud. No publiques ni envíes a revisión de App Store.
- No uses el iPhone 14 para probar con la cuenta real ni toques sus datos: solo confirma que la build llega a TestFlight.
- Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala.

## Cómo se sabe que está bien
- La 2.3.1 nueva aparece procesada en TestFlight para el grupo interno, el preflight terminó en OK, la extensión va firmada y el cierre trae el número.
- La tabla del inventario muestra cada PR y cada card done de 2.3.1 dentro de la build, o la subida no se hizo y hay un `BLOQUEANTE:` con lo que falta.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo o «Nada»).
