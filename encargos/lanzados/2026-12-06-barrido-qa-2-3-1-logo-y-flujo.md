Yala
# Barrido QA de 2.3.1 con el arreglo del logo y Flujo de caja ya dentro, antes de la subida a TestFlight
---
card: tablero-barrido-de-qa-de-2-3-1-con-el-logo-y-flu-jfom
toca: docs/qa/barrido-2-3-1-logo-y-flujo/, YalaUITests/BarridoQA231LogoYFlujo/, tickets/backlog/2026-12-06-barrido-qa-2-3-1-logo-y-flujo.md, tickets/done/2026-12-06-barrido-qa-2-3-1-logo-y-flujo.md
esfuerzo: high
cierre: cierra-sola
depende: Yala/logo-del-catalogo-en-modo-nube, Yala/flujo-mes-que-no-cuadra
---

Pedido de Jürgen (6-dic, 17:59 Lima): «mete un barrido y una subida a test flight», en cola detrás del arreglo del logo. Esta es la primera de las dos. Usa la skill /barrido-qa. Esta sesión no arregla nada de la app: reporta y crea cards. La subida lee este cierre.

## Paso 0 — que lo que se barre sea el código nuevo (antes de gastar una hora)
Esta sesión espera en la cola a que cierren las sesiones del logo (`Yala/logo-del-catalogo-en-modo-nube`) y de Flujo de caja (`Yala/flujo-mes-que-no-cuadra`), pero esas sesiones cierran con auto-merge sin esperar el CI: el PR puede seguir abierto al arrancar tú.
1. `git fetch` y busca los dos PR por su rama (`gh pr list --state all --search "head:encargo/2026-12-06-logo-del-catalogo-en-modo-nube"` y lo mismo con `encargo/2026-12-06-flujo-mes-que-no-cuadra`).
2. Si alguno sigue abierto con el CI corriendo, espera con una línea de avance cada 3 min, hasta 60 min.
3. Confirma con `git merge-base --is-ancestor` que el commit de merge de cada uno está en `origin/2.3.1`. Si alguno no entró (rojo, conflicto, trabado, cerrado sin merge, o la sesión cerró sin PR), **no barras código viejo**: checkpoint y `BLOQUEANTE:` con el PR y qué le pasa, para que Frank lance un destrabe.
4. Con los dos dentro, trabaja sobre `origin/2.3.1` actual en un worktree (no hagas checkout en ~/Yala). Candado del iPhone 14: `python3 ~/.claude/hooks/candado_dispositivo.py estado`.

## Contexto
- El barrido anterior es `docs/qa/barrido-2-3-1-tras-tirones/` (PR #1349). No repitas lo que ya pasó ahí y no cambió.
- Desde entonces entró a 2.3.1: tirones 8 (#1352: cambiar de pestaña sin repintar lo oculto, Flujo de caja, Planificación, Estadísticas), estabilidad (#1351: lunes pagado tarde y una sola renovación de sesión), claridad en Salud financiera y pagos (#1355: presupuesto que aún no cuenta, widget de pagos, Configurar Panel), la Bandeja que busca el movimiento del banco al abrirla desde la notificación (#1356), Sentry sin vigilante de cuelgues ni registro de toques (#1357; el aviso de cierre inesperado sigue), los 3 commits que eran de 2.4 (#1354, solo docs y prueba de recarga), la guía de novedades (#1353), **Flujo de caja: el mes que no cuadra** (ajustes de saldo como partida propia, línea libre que no absorbe fijos futuros, fijo apagado que no reaparece) y **el logo del catálogo en Modo Nube** (columna nueva en el servidor, sin desplegar aún). Saca la lista real con `git log` y `gh pr list --base 2.3.1 --state merged` desde el commit del PR #1349.
- El último TestFlight de 2.3.1 es la build 3; **no trae** nada de lo anterior. La subida de la build nueva va después de este barrido.
- Cards de 2.3.1: `tablero listar --proyecto Yala --version 2.3.1`. Hallazgos: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos`. No dupliques cards ni PR.

## Qué se pide
1. Orden de las pruebas (regla de Jürgen): primero todo lo que se pueda probar en **Yala Dev** (staging) y en simulador; después lo que necesite un solo dispositivo con **TestFlight en el iPhone 14 de QA**; al final lo de dos dispositivos. El teléfono personal de Jürgen («iPhone de Jurgen», 18 Pro Max) no se usa nunca.
2. Solo lo indispensable: flujos graves que el simulador no reproduce bien y lo nuevo desde el barrido anterior: Flujo de caja (el mes cuadra con ajustes y transferencias; la línea libre; un fijo apagado), Panel y Salud financiera, Pagos planificados (widget, logo elegido a mano en el editor), Bandeja, Presupuestos, Registros, Compartido, cambiar de pestaña, volver del fondo, y un recorrido corto de lo crítico (entrar, registrar, editar, borrar, presupuestos, pagos, cierre de sesión en Yala Dev). Lo que una prueba automática en verde ya cubre no se repite a mano.
3. **Lo del iPhone 14 con TestFlight** (segundo bloque): solo lo que el simulador no reproduce (cuenta real de iCloud o de Google, widgets reales, push, Apple Pay) y que pueda estar en la build 3 instalada. Lo nuevo de este barrido no está en esa build: no lo pruebes ahí; anótalo para la verificación posterior a la subida. **No actualices TestFlight en esta sesión** (la actualización en el iPhone 14 es solo de la sesión de verificación).
4. **Lo de dos dispositivos** (último bloque): en la Max puedes usar hasta dos simuladores con cuentas de prueba de staging (tienes permiso para el segundo simulador); usa eso para lo que se pueda. Si staging aún no tiene la columna nueva del logo (`bash qa/cloud/g41_01-remote.sh staging state`, solo lectura; si el número de `g41` cambió, el de su PR), el cruce del logo entre dos dispositivos no se puede probar: déjalo anotado para Jürgen con guion de 3 a 5 pasos y di que depende del despliegue de Dan. Lo que ni dos simuladores reproduzcan, solo anotado.
5. Cards «in qa» de 2.3.1 que puedas probar tú: pruébalas con evidencia, coméntalas y pásalas a done si funcionan. A Jürgen solo le dejas lo que exige una persona.
6. Ante un fallo grave: mídelo primero contra la versión publicada (2.3 del App Store) y contra la build 3 de 2.3.1 si se puede; anota si viene de antes o entra con 2.3.1 y con qué PR. No lo arregles aquí: pregunta con `preguntar-bot` si entra a 2.3.1 y sigue con lo demás.
7. Cada hallazgo nuevo: card propia en el backlog de 2.3.1 con cierre autónomo, gravedad y nota clara de **si frena la subida**. El `toca:` permite un solo ticket, `tickets/backlog/2026-12-06-barrido-qa-2-3-1-logo-y-flujo.md`, con una sección por hallazgo.
8. Si un flujo determinista nuevo merece fijarse, una prueba de interfaz en `YalaUITests/BarridoQA231LogoYFlujo/`. Si no, la carpeta queda vacía y lo dices.
9. Entrega: artifact visual de Claude (no Markdown, PDF ni texto plano) con lo probado, hallazgos con captura, gravedad, si frenan la subida, cards creadas o pasadas a done y lo que queda para Jürgen. Deja el informe también en `docs/qa/barrido-2-3-1-logo-y-flujo/`. En el cierre, una línea explícita: «La subida final puede seguir: sí/no, porque…». Si hay `BLOQUEANTE:` o un hallazgo grave sin resolver, la línea es «no».

## DATOS REALES SIN RASTRO (regla de Jürgen, obligatoria en el iPhone 14)
El TestFlight del iPhone 14 tiene la cuenta REAL de Google de Jürgen (la misma de su teléfono personal) con sus datos reales en la nube.
- No modifiques ni borres ningún dato existente: registros, cuentas, presupuestos, pagos, categorías, ajustes.
- Puedes crear datos de prueba solo si hace falta, siempre con el texto `PRUEBA-` al inicio; antes de cerrar los borras todos y compruebas que no quedó ninguno. La lista de lo creado y borrado va en el cierre.
- Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, fuerces restaurar, desinstales ni reinstales el TestFlight.
- En Yala Dev nunca entres con la cuenta de Jürgen; usa las de prueba de staging (`test@yala-app.pe`). Ahí sí puedes vaciar y cerrar sesión.
- Si el iPhone 14 está ocupado (candado), sigue con otra cosa o con el simulador; no reintentes en bucle.

## Cómo trabajar
- Máquina: Max (más simuladores; el iPhone 14 está conectado a la Max). Hasta dos simuladores a la vez, solo para lo del punto 4. Pipeline serial: build con `xcodebuild -jobs 2` sin simulador encendido, luego encender, probar y apagar. Borra tu DerivedData al arrancar y al cerrar; apaga y limpia los simuladores que uses.
- Pruebas de interfaz: solo las que toca el cambio, la suite completa una sola vez al final; si una falla 2 veces por timeout, anótala como inestable y sigue; tope total 30 min; ninguna espera de más de 3 min sin escribir avance. Antes de compilar mira la carga.
- Toma el turno de merge con `turno_merge.py`. Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala.
- Accesos que falten: `preguntar-bot`. No inventes credenciales.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de la app. Nada de producción, App Store Connect, despliegues ni subir builds.

## Cómo se sabe que está bien
- Informe en `docs/qa/barrido-2-3-1-logo-y-flujo/`, ticket y cards de cada hallazgo con si frena la subida, artifact visual enlazado y la línea «La subida final puede seguir: sí/no». Cero datos `PRUEBA-` en la cuenta real al cerrar.
- Un PR contra 2.3.1 en auto-merge con solo lo de `toca:`; cierra sin esperar el CI.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo o «Nada»).

## Paso 0 — decisiones (sesión del 6-dic, 19:30)

- **Base:** los dos PR del depende (Flujo de caja #1358 y logo #1359) entraron a `origin/2.3.1` (19:48 y 20:11). Mientras su CI corría se probó un árbol con los dos fusionados en local; al entrar, `git diff` contra `origin/2.3.1` en `Yala/`, `YalaWidgets/` y el proyecto salió vacío: se barrió el código nuevo.
- **iPhone 14:** no se abrió el TestFlight. Nada de lo nuevo está en la build 3 y lo que sí está ya lo cubrió el barrido anterior. Cero datos `PRUEBA-` creados en la cuenta real.
- **Dos dispositivos:** no se montaron dos simuladores con staging: no hay credencial de la cuenta de pruebas para el simulador y lo único grave que lo pedía (el cruce del logo) espera el despliegue de Dan (gateways en v13). Queda guion para Jürgen.
- **Prueba de interfaz:** una nueva, `BandejaDejarParaDespuesConGrupoUITests`, porque el «hecha cuando» de la card de la Bandeja no tenía prueba de punta a punta.
- **Tickets de `tickets/qa/`:** sin mover (fuera del `toca:`), con su motivo en el informe.
- **Pase de estrés:** corto, en el 17 Pro con texto al máximo y modo oscuro; el barrido no cambia la app.
