Yala
# Barrido QA de 2.4, parte A: la app entera con todo lo de 2.4 ya mergeado, menos ventas en cuotas
---
toca: docs/qa/barrido-2-4-build-1/parte-a/, YalaUITests/BarridoQA24/ParteA/, tickets/backlog/2026-12-11-barrido-qa-2-4-parte-a.md, tickets/done/2026-12-11-barrido-qa-2-4-parte-a.md
esfuerzo: high
cierre: cierra-sola
pruebas-ui: si
card: tablero-barrido-qa-de-2-4-parte-a-la-app-entera-e6ij
---

Pedido de Jürgen (9-dic, t2338u): «Y después de todo lo encolado mete un barrido y un TestFlight 2.4 build 1». El 11-dic (t2359s12957-resp) aprobó partir el barrido para que arranque ya con lo que entró, sin esperar a la última sesión. Esta es la **parte A**: todo 2.4 ya mergeado, **menos ventas en cuotas**, que sigue en construcción y la barre la parte B (`Yala/barrido-qa-2-4`). La subida (`Yala/subida-testflight-2-4-build-1`) espera a las dos y lee los dos cierres. Usa la skill /barrido-qa. Esta sesión no arregla nada de la app: prueba, reporta y crea cards. Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar».

Es el primer barrido de 2.4 y el primero antes de su primer TestFlight: recorre la app entera, no solo lo nuevo.

## Paso 0 · que lo que se barre sea el código final (antes de gastar horas)
1. `git fetch`. Lista los PR con base `2.4` desde el #1413 (`gh pr list --base 2.4 --state all --limit 80`). Al 11-dic 10:55 Lima estaban todos mergeados, hasta el #1435 (vista Más) y el #1434 (Metas). Confirma con `git merge-base --is-ancestor` que están dentro de `origin/2.4`.
2. Si alguno de esos sigue abierto con el CI corriendo, espera con una línea de avance cada 3 min, hasta 60 min. Si alguno no entró (rojo, conflicto, cerrado sin merge), **no barras código viejo** en esa área: anótalo con `BLOQUEANTE:` y el PR, y barre lo demás.
3. **Fuera de esta parte:** ventas en cuotas (rama `encargo/…-ventas-en-cuotas-2-4-construir`, sin mergear). Si su PR entra mientras barres, no lo persigas: es de la parte B. No pruebes pantallas de ventas en cuotas aunque aparezcan.
4. Anota qué despliegue de servidor quedó pendiente para Dan según los cierres (presupuestos lote 2: esquema de iCloud y modo Nube; lote 3: gateway; préstamos: columna nueva de grupos; metas; conciliador si dejó algo). Lo que dependa de un despliegue que no está, pruébalo en lo que funcione sin él y márcalo «espera despliegue de Dan»; no es hallazgo de la app.
5. Trabaja sobre `origin/2.4` actual en un worktree (no hagas checkout en ~/Yala). Candado del iPhone 14: `python3 ~/.claude/hooks/candado_dispositivo.py estado`.

## Contexto
- Lo nuevo de 2.4 desde el cierre de 2.3.1 (PR #1413 en adelante): Nube con dos teléfonos que se cruzan (#1411, #1418), avisos y notificaciones (#1407, #1408, #1416), Live Activities (#1409), tutoriales y guías, integraciones, conciliador (#1422), presupuestos con IA (lotes 1 a 4), préstamos entre personas (#1426), cuentas (#1427, #1428), cuotas (#1431), metas (#1434), vista Más con la opción B (#1435) y lo que liste `git log`. Saca la lista real del log.
- Barridos anteriores: `docs/qa/barrido-2-3-1-final/` y los de 2.3.1. Vuelve a probar los hallazgos marcados como arreglados.
- Cards de 2.4: `tablero listar --proyecto Yala --version 2.4`. Hallazgos: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos`. No dupliques cards ni PR. La parte B puede correr a la vez en la otra máquina: antes de crear una card, busca si ya existe.

## Qué se pide
1. **Orden de las pruebas** (regla de Jürgen): primero todo lo que se pueda en **Yala Dev** (staging) y en simulador; después lo de un solo dispositivo con **TestFlight en el iPhone 14 de QA**; al final lo de dos dispositivos. El teléfono personal de Jürgen («iPhone de Jurgen», 18 Pro Max) no se usa nunca.
2. **Recorrido profundo en Yala Dev y simulador**, la app entera con datos realistas, iPhone chico y grande, claro y oscuro: entrada y primeros pasos, Panel (con el widget nuevo), Registros, Presupuestos (predicción, límite, avisos), Pagos planificados, Cuotas (compras en cuotas y préstamos del banco), Metas, Bandeja, Flujo de caja, Estadísticas, Planificación, vista Más nueva, conciliador, préstamos entre personas, cuentas (lista, desarchivar varias con Deshacer y límite gratis de 4, formulario, tarjetas de crédito, cambio de divisa y cancelar a mitad con una cuenta `PRUEBA-…`), avisos, Live Activities, Compartido y grupos (solo staging), Ajustes, exportar, cerrar sesión en staging, volver del fondo. Idiomas es-419, en, pt-BR y ja en las pantallas principales; accesibilidad (XXL, VoiceOver en registrar, presupuestos, metas y préstamos, contraste oscuro); ancho (iPad) en Panel y Flujo de caja; fluidez. Lo que una prueba automática en verde cubre no se repite a mano, pero se mira una vez.
3. **iPhone 14 con TestFlight** (segundo bloque): lo instalado es 2.3.1; lo nuevo de 2.4 no está ahí: no lo pruebes en TestFlight, anótalo para la verificación posterior a la subida. Solo regresiones de lo que el simulador no reproduce (cuenta real, widgets, push y notificación del banco). **No actualices TestFlight.**
4. **Dos dispositivos** (último bloque): con cuentas de staging, Compartido y grupos, préstamos entre dos personas, metas compartidas si las hay, Nube con dos teléfonos y sincronización de iCloud. Tienes permiso para un segundo simulador o para el iPhone 14 por DeviceMCP (en Yala Dev). Lo que no se pueda reproducir, anotado para Jürgen con un guion de 3 a 5 pasos.
5. **Cards «in qa» de 2.4** que puedas probar tú (menos ventas en cuotas): con evidencia, coméntalas y pásalas a done si funcionan. A Jürgen solo lo que exige una persona.
6. **Ante un fallo grave**: mídelo primero contra la versión publicada (App Store) y contra 2.3.1; anota si viene de antes o entra con 2.4 y con qué PR. No lo arregles aquí; anótalo y sigue.
7. **Cada hallazgo nuevo**: card propia en el backlog de 2.4 con cierre autónomo, gravedad y nota de **si frena la subida**. Un solo ticket, `tickets/backlog/2026-12-11-barrido-qa-2-4-parte-a.md`, con una sección por hallazgo (pasa a `tickets/done/` al cerrar).
8. Si un flujo determinista nuevo merece fijarse, una prueba en `YalaUITests/BarridoQA24/ParteA/`; si no, la carpeta queda vacía y lo dices.
9. **Entrega**: artifact visual de Claude (no Markdown, PDF ni texto plano) con lo probado por área, hallazgos con captura, gravedad, si frenan la subida, despliegues pendientes de Dan, cards creadas o pasadas a done y lo que queda para Jürgen. Informe también en `docs/qa/barrido-2-4-build-1/parte-a/`. En el cierre y en el informe, una línea explícita: «La subida puede seguir (parte A): sí/no, porque…». Si hay `BLOQUEANTE:` o un hallazgo grave sin resolver, «no». Un despliegue pendiente de Dan no es «no» por sí solo: lo mide la subida.

## DATOS REALES SIN RASTRO (obligatoria en el iPhone 14)
El TestFlight del iPhone 14 tiene la cuenta REAL de Jürgen con sus datos reales en la nube.
- No modifiques ni borres ningún dato existente.
- Datos de prueba solo si hace falta y con `PRUEBA-` al inicio; antes de cerrar los borras todos y compruebas que no quedó ninguno. La lista de lo creado y borrado va en el cierre.
- Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, fuerces restaurar, desinstales, reinstales ni actualices el TestFlight. Nunca conectes ni desconectes integraciones reales. Ningún pago real.
- En Yala Dev nunca con la cuenta de Jürgen; solo `test@yala-app.pe`. Si no tienes su contraseña, no la pidas ni la busques: sigue con el simulador.
- Si el iPhone 14 está ocupado (candado), sigue con otra cosa; no reintentes en bucle.

## Cómo trabajar
- La máquina la asigna el coordinador. Hasta dos simuladores si la máquina lo permite (en la Mini, uno más el iPhone 14). Pipeline serial: `xcodebuild -jobs 2` sin simulador encendido, luego encender, probar y apagar. Borra tu DerivedData al arrancar y al cerrar; apaga y limpia los simuladores; borra las cachés de XcodeBuildMCP de worktrees que ya no existen. Sin preguntar.
- **Compila una sola vez y reusa** (decisión de Jürgen del 11-dic): `xcodebuild build-for-testing` con `-destination 'platform=iOS Simulator,id=<udid>'` (no genérico) y `-derivedDataPath` propio; después, cada tanda filtrada con `xcodebuild test-without-building -only-testing:…` sobre ese build. Recompila solo si cambia el código que pruebas (aquí casi nunca: no arreglas la app).
- Pruebas de interfaz: solo las del barrido, la suite completa una sola vez al final; si una falla 2 veces por timeout, anótala como inestable y sigue; ninguna espera de más de 3 min sin avance.
- Toma el turno de merge con `turno_merge.py`. Commits y PR sin firma de IA. No toques los `.ckdb` sin commitear de ~/Yala. Nunca esperes el CI ni el merge de otro PR fuera del paso 0.
- Accesos que falten: `preguntar-bot`. No inventes credenciales, permisos ni decisiones de seguridad.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de la app. Nada de producción, App Store Connect, despliegues ni subir builds. Nada de ventas en cuotas.

## Cómo se sabe que está bien
- Informe en `docs/qa/barrido-2-4-build-1/parte-a/`, ticket y cards de cada hallazgo con si frena la subida, artifact visual enlazado y la línea «La subida puede seguir (parte A): sí/no». Cero datos `PRUEBA-` en la cuenta real al cerrar.
- Un PR contra 2.4 en auto-merge con solo lo de `toca:`; cierra sin esperar el CI ni ningún otro PR.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección» (o «Nada»).
