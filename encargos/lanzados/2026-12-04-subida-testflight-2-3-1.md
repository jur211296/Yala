Yala
# Subir Yala 2.3.1 (build 1) a TestFlight con la comprobación previa en verde y las notas de prueba para Jürgen
---
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-3-1-build-1/, docs/guias/novedades-2-3/, tickets/backlog/2026-12-04-testflight-2-3-1-build-1.md, tickets/done/2026-12-04-testflight-2-3-1-build-1.md, encargos/lanzados/2026-12-04-subida-testflight-2-3-1.md
esfuerzo: medium
cierre: cierra-sola
depende: Yala/todo-lo-abierto-entra-a-2-3-1
card: tablero-subida-de-yala-2-3-1-a-testflight-versio-rxv7
---

Pedido de Jürgen (4-dic, 10:55 Lima): una sesión que deje todo entrando a 2.3.1 y después una de TestFlight. Esta es la segunda. Decisión de Jürgen (4-dic, 11:01 Lima): la versión sube a 2.3.1 con **build 1** (`CFBundleVersion` = 1), no con el siguiente número después del 16. Es una build de prueba para el grupo interno; no se envía a la tienda.

## Contexto
- La app hoy dice «Versión 2.3 (Build 16)» (`MARKETING_VERSION = 2.3`, `CURRENT_PROJECT_VERSION = 16` en 24 lugares de `Yala.xcodeproj/project.pbxproj`). En TestFlight está la 2.3 (16).
- Receta: la de la build 16 (`docs/qa/testflight-2-3-16/` y su ticket `2026-12-01-testflight-2-3-build-16`; los archivos del archivo y la subida de aquella vez están en `~/Claude/entregas/2026-12-01-testflight-2-3-build-16/`), incluida la extensión `YalaNotificacionSinDuplicar` firmada dentro de `PlugIns/`.
- Referencia del estado de 2.3.1: el barrido de QA del iPhone 14 (PR #1321, https://github.com/jur211296/Yala/pull/1321, informe `docs/qa/barrido-2-3-1-antes-primer-testflight/lista.md`). Lo nuevo de 2.3.1 y los flujos críticos pasaron; dejó dos hallazgos bajos que NO frenan esta build y se arreglan en un encargo posterior: no los arregles aquí, menciónalos en las notas como conocidos.
- La sesión anterior (`Yala/todo-lo-abierto-entra-a-2-3-1`) dejó todo lo abierto entrando a 2.3.1, vació `pendingProductionDeploy` y puso al día los `.ckdb`. Lee su cierre y su PR antes de empezar.

## Qué se pide
1. `git fetch` y `gh pr list --base 2.3.1 --state open`. Si hay PR abiertos con el CI corriendo, espera con avance cada 3 min hasta 60 min. Pasado ese tiempo, sube igual con lo mergeado y deja escrito en las notas y en el cierre qué PR faltó y qué cambio no lleva. Si el CI de `2.3.1` está en rojo por un fallo real de compilación, no subas: `BLOQUEANTE:` con la causa. Si la sesión anterior dejó un `BLOQUEANTE:` o una card «Espera decisión», léela: si hace la build inútil para probar, no subas, deja checkpoint y card «Espera decisión» para Jürgen; si no, sube y menciónalo en las notas.
2. **Versión y build.** Pasa `MARKETING_VERSION` a `2.3.1` y `CURRENT_PROJECT_VERSION` a `1` en todos los targets del proyecto (app, extensiones, widgets, pruebas), igual en todos. `git grep` por otros lugares que fijen la versión a mano (Sentry release, metadatos, docs de la guía) y cámbialos solo si de verdad la fijan; di en el cierre cuáles. En el `.xcarchive` confirma con `plutil` que `CFBundleShortVersionString` = 2.3.1 y `CFBundleVersion` = 1 en la app y en cada `.appex`, y que la pantalla Ajustes dirá «Versión 2.3.1 (Build 1)».
3. **Comprueba que App Store Connect acepta la build 1 para la versión 2.3.1 ANTES de archivar.** Con `asc` y la clave `.p8` (como la build 16): lista las builds de la app y el tren de versión 2.3.1, y confirma que no existe ya una build 1 de 2.3.1 y que App Store Connect no la rechaza por número (el número de build solo tiene que ser único dentro de su versión). Si ya existe una 2.3.1 (1), o si la API la rechaza, no inventes otro número: `BLOQUEANTE:` para Jürgen con lo que viste y la propuesta (siguiente número libre dentro de 2.3.1). No crees ni envíes a revisión una versión de App Store.
4. Antes de archivar, comprueba con `cktool` (solo lectura) que los esquemas de Producción de iCloud tienen todos los campos del modelo de hoy; corre `PersonalCloudKitSchemaParityTests`. Si falta alguno, no lo des de alta tú: `BLOQUEANTE:` para Jürgen.
5. Archiva y sube con firma en la nube con la clave `.p8` de App Store Connect, como la build 16. **Corre `scripts/asc-preflight.sh <ruta-al-.xcarchive>` antes de subir.** Ya no debería frenar por el campo de Compartido (`CD_subcategoryFromGroupID`): `pendingProductionDeploy` quedó vacío. Si frena por eso o por otra causa, no edites el script ni la lista y no subas: `BLOQUEANTE:` con su salida completa. Confirma en el `.xcarchive` que la `.appex` está dentro de `PlugIns/` y firmada (`codesign -dv --verbose=4` y `codesign --verify --deep --strict`), dSYM a Sentry con la asociación de commits, distribución al grupo interno con el iPhone 14 como tester interno, y que App Store Connect procesó la build sin avisos. Si fallan credenciales o firma, no las inventes: `BLOQUEANTE:`. No envíes a revisión de App Store.
6. Si el PR 1315 (Sentry sin ciudad) entró y el cierre de la sesión anterior dice que falta redesplegar el Worker del gateway, ponlo en las notas y en el cierre como pendiente de Dan o de Jürgen. No lo despliegues y no bloquea la subida.
7. Notas de prueba en español neutro latinoamericano y en lenguaje de usuario en `docs/qa/testflight-2-3-1-build-1/`: qué trae 2.3.1 respecto de la 2.3 (16) (sácalo de los PR mergeados en 2.3.1 y de `tickets/done/`; agrupado por lo que la persona ve: Solo gastos, Compartido incluida la categoría elegida por ti, Dividir una boleta, Bandeja, legal en más idiomas, Panel y fluidez, etc.), y qué probar primero (solo lo que el barrido dejó en «in qa» para Jürgen, con un guion corto; no pongas lo que el barrido ya probó; el fluido del Panel ya tiene su visto bueno). Menciona que todo Compartido es gratis, incluido «Dividir una boleta» por foto, voz y texto, y los dos hallazgos bajos como conocidos. Pon al día la guía de novedades conservando los ids. Pega las notas en TestFlight como «Qué probar».
8. Un PR contra `2.3.1` en auto-merge con los cambios del repo (versión, notas, guía, ticket y card). Espera como máximo ~5 min por si choca y cierra sin esperar el CI.
9. Entrega: artifact visual de Claude con el número de versión y build, qué incluye, qué no entró, y qué probar primero.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de código de la app: los bugs van a cards. Nada de producción salvo la subida a TestFlight. No despliegues gateway, web, conector ni esquemas de iCloud. No publiques en App Store.
- Los dos hallazgos bajos del barrido no se arreglan aquí.
- Sin firma de IA en commits ni en el PR.

## Cómo se sabe que está bien
- La versión 2.3.1 (1) aparece procesada en TestFlight para el grupo interno, la extensión de avisos va firmada, `scripts/asc-preflight.sh` terminó en OK, y el cierre trae el número y el enlace al informe.
- Las notas están pegadas en «Qué probar» y en `docs/qa/testflight-2-3-1-build-1/`.
- El cierre lista qué PR de 2.3.1 faltó, si faltó alguno, y si queda el redespliegue del Worker pendiente.

## Cómo trabajar (común)
- Sin firma de IA en commits ni en el PR. No toques los `.ckdb` sin commitear del árbol principal de ~/Yala (trabaja siempre en tu worktree; si el trabajo choca con ellos, para y avisa con `BLOQUEANTE:`). Todo texto en español neutro latinoamericano.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; si el iPhone 14 está ocupado (candado de flota), sigue con otra cosa o con un simulador y nunca reintentes en bucle. Apaga y borra los simuladores que usaste.
- Pipeline serial en la Mini: limpia sims muertos y DerivedData de sesiones ya cerradas, build con `xcodebuild -jobs 2` sin simulador booteado, después arranca 1 simulador, corre las pruebas y apágalo. Nada de build con el simulador ya booteado ni de pruebas mientras compila. Un solo DerivedData de esta sesión, sin caché de compilación, borrado al cerrar, y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Pruebas de interfaz: solo las que toca el cambio; la suite completa, una sola vez al final. Si una prueba falla 2 veces por timeout, anótala como inestable y sigue. Tope total de 30 min en pruebas de interfaz. Ninguna espera de más de 3 min sin escribir avance (qué corre y cuánto lleva). Antes de compilar mira la carga: si otra sesión compila con xcodebuild y la carga pasa los núcleos, espera en tramos cortos, no en paralelo.
- Toma el turno de merge con `turno_merge.py` antes de mergear o empujar al final.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Si creaste una clave o secreto en el Llavero, al cerrar va a 1Password (vault Yala); no lo dejes solo en el Llavero.
- Al cerrar deja la Mini limpia: apaga los simuladores que usaste, borra su data, quita el worktree y las cachés de XcodeBuildMCP si el PR ya entró.

## Cierre
Cierra sola con `/cerrar-total` cuando el trabajo esté completo y mergeado (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. Enlázalo en «Qué salió».

## Paso 0 — decisiones (resueltas por Frank en modo semi, 4-dic 17:40 Lima)

1. **PR pendientes:** ninguno abierto contra `2.3.1` al empezar (`gh pr list`). Se archiva sobre `origin/2.3.1` = merge de la limpieza técnica dos. CI de `2.3.1`: verde en los últimos commits; el del último merge, en curso.
2. **Sesión anterior** (esquemas de iCloud al día, PR mergeado): sin `BLOQUEANTE:`; `pendingProductionDeploy` vacío.
3. **Número:** 2.3.1 (1). `asc builds next-build-number --version 2.3.1` = 1, ninguna build ni subida de 2.3.1. `manageAppVersionAndBuildNumber` pasa a `false` en las opciones de exportación (en la 16 iba en `true`) para que Xcode no cambie el 1.
4. **Versión:** solo `project.pbxproj` (24 bloques). Info.plist de widgets lee las variables; Sentry y Ajustes leen el bundle. `WhatsNewConfig` compara major.minor: 2.3.1 enseña Novedades de 2.3 (no se toca: es código). `MIN_SUPPORTED_BUILD` = 0 en los dos entornos del gateway: bajar de 16 a 1 no fuerza actualización.
5. **iCloud:** `cktool export-schema` de Producción de `yala` y `yala.groups` igual al repo.
6. **Notas:** la Bandeja con IA va apagada en producción (`BANDEJA_IA = "off"`): se dice que aún no se ve. «Qué probar primero» = la prueba de Apple Pay sin permiso del lote legal (lo único en qa que pide el teléfono de Jürgen); el fluido del Panel ya tiene visto bueno.
7. **Worker del gateway:** el PR de Sentry sin ciudad dice que el gateway no está desplegado; queda como pendiente de Dan o Jürgen, sin desplegar.
8. **Pase de estrés:** no aplica: la subida no cambia la interfaz.
