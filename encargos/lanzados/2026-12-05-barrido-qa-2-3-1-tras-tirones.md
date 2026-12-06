Yala
# Barrido QA de 2.3.1 después de los tirones, antes de la subida final a TestFlight
---
toca: docs/qa/barrido-2-3-1-tras-tirones/, YalaUITests/BarridoQA231TrasTirones/, tickets/backlog/2026-12-05-barrido-qa-2-3-1-tras-tirones.md, tickets/done/2026-12-05-barrido-qa-2-3-1-tras-tirones.md
esfuerzo: high
cierre: cierra-sola
depende: Yala/tirones-2-3-1-verificar-en-testflight
card: tablero-barrido-qa-de-2-3-1-despues-de-los-tiron-19mz
---

Pedido de Jürgen (5-dic, 17:48 Lima): después de la sesión que verifica los tirones en TestFlight, un barrido de QA y después una subida a TestFlight. Esta es la primera de las dos. Usa la skill /barrido-qa. Esta sesión no arregla nada de la app: reporta y crea cards. La subida final depende de este cierre y lo va a leer.

## Contexto
- El barrido anterior de 2.3.1 es `docs/qa/barrido-2-3-1-antes-primer-testflight/` (PR #1321). No repitas lo que ya pasó ahí y no cambió.
- Desde entonces entró a 2.3.1, entre otros: las siete sesiones de tirones al navegar (PR #1334, #1338, #1339, #1340, #1341, #1342 y la de las trabas restantes), el lote de pruebas y pulido de hallazgos del 5-dic, el vocabulario de la web y lo que liste `git log` desde el commit del PR #1321. Saca la lista real con `git log` y `gh pr list --base 2.3.1 --state merged`.
- La sesión anterior (`Yala/tirones-2-3-1-verificar-en-testflight`) subió la 2.3.1 build 2 y midió antes y después en el iPhone 14 con datos reales. Lee su cierre antes de empezar: no repitas sus mediciones.
- Cards de 2.3.1 abiertas: `tablero listar --proyecto Yala --version 2.3.1`. Hallazgos: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos`. No dupliques cards ni PR.

## Qué se pide
0. `git fetch`, worktree sobre `origin/2.3.1` (no hagas checkout en ~/Yala). Candado del iPhone 14: `python3 ~/.claude/hooks/candado_dispositivo.py estado`.
1. Orden de las pruebas (regla de Jürgen): primero todo lo que se pueda probar en **Yala Dev** (staging); después lo que necesite un solo dispositivo con **TestFlight en el iPhone 14**; al final, solo anotado para Jürgen, lo que exija dos dispositivos. El teléfono personal de Jürgen («iPhone de Jurgen», 18 Pro Max) no se usa nunca.
2. Prueba solo lo indispensable: lo nuevo desde el barrido anterior (sobre todo que los arreglos de los tirones no rompieron flujos: Panel, Registros con filtros y «Todo el tiempo», Bandeja, Flujo de caja, Presupuestos, Pagos planificados, Compartido, cambio de pestañas, volver del fondo) y un recorrido corto de los flujos críticos (entrar, registrar un gasto, editarlo, borrarlo, presupuestos, pagos, Panel, cierre de sesión en Yala Dev). Lo que una prueba automática en verde ya cubre no se repite a mano.
3. Cards «in qa» de 2.3.1 que puedas probar tú: pruébalas con evidencia, coméntalas y pásalas a done si funcionan. A Jürgen solo le dejas lo que exige una persona, con guion de 3 a 5 pasos.
4. Ante un fallo grave, mídelo primero contra la versión publicada (2.3 del App Store) y contra la build 1 de 2.3.1 si se puede; anota si viene de antes o entra con 2.3.1 y con qué PR. No lo arregles aquí.
5. Cada hallazgo nuevo: card propia en el backlog de 2.3.1 con cierre autónomo, gravedad y nota clara de **si frena la subida final** o no. El `toca:` permite un solo ticket, `tickets/backlog/2026-12-05-barrido-qa-2-3-1-tras-tirones.md`, con una sección por hallazgo; cada card enlaza la suya.
6. Si un flujo determinista nuevo merece fijarse, una prueba de interfaz en `YalaUITests/BarridoQA231TrasTirones/`. Si no, la carpeta queda vacía y lo dices.
7. Entrega: artifact visual de Claude (no Markdown, PDF ni texto plano) con lo probado, hallazgos con captura, gravedad, si frenan la subida, cards creadas o pasadas a done y lo que queda para Jürgen. Deja el informe también en `docs/qa/barrido-2-3-1-tras-tirones/`. En el cierre, una línea explícita: «La subida final puede seguir: sí/no, porque…».

## DATOS REALES SIN RASTRO (regla de Jürgen, obligatoria en el iPhone 14)
El TestFlight del iPhone 14 tiene la cuenta REAL de Google de Jürgen (la misma de su teléfono personal) con sus datos reales en la nube.
- No modifiques ni borres ningún dato existente: registros, cuentas, presupuestos, pagos, categorías, ajustes.
- Puedes crear datos de prueba solo si hace falta, siempre con el texto `PRUEBA-` al inicio, y antes de cerrar los borras todos y compruebas que no quedó ninguno. La lista de lo creado y borrado va en el cierre.
- Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, fuerces restaurar, desinstales ni reinstales el TestFlight.
- En Yala Dev nunca entres con la cuenta de Jürgen; usa las de prueba de staging. Ahí sí puedes vaciar y cerrar sesión.

## Cómo trabajar
- En la Mini un solo simulador; en la Max hasta dos. Pipeline serial: build con `xcodebuild -jobs 2` sin simulador encendido, luego encender, probar y apagar. Borra tu DerivedData al arrancar y al cerrar.
- Pruebas de interfaz: solo las que toca el cambio; tope total 30 min. Si una falla 2 veces por timeout, anótala como inestable y sigue. Ninguna espera de más de 3 min sin escribir avance.
- Si el iPhone 14 está ocupado (candado), sigue con otra cosa o con el simulador; no reintentes en bucle.
- Toma el turno de merge con `turno_merge.py`. Sin firma de IA en commits ni PR. No toques los `.ckdb` sin commitear de ~/Yala.

## Qué NO hay que tocar
- Solo lo de `toca:`. Ningún arreglo de la app. Nada de producción, App Store Connect ni subir builds.

## Cómo se sabe que está bien
- Informe en `docs/qa/barrido-2-3-1-tras-tirones/`, ticket y cards de cada hallazgo con si frena la subida, artifact visual enlazado y la línea «La subida final puede seguir».
- Un PR contra 2.3.1 en auto-merge con solo lo de `toca:`; cierra sin esperar el CI. Cero datos `PRUEBA-` en la cuenta real al cerrar.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo o «Nada»).

## Paso 0 — decisiones (resueltas en autónomo, bypass; modo nocturno)

1. **La sesión de la que depende no terminó.** La verificación en TestFlight dejó checkpoint (PR borrador #1348): la build 2
   no se subió porque Producción de iCloud no tiene `CD_InboxDraft.CD_chosenGroupID` (re-medido 22:23 con `cktool`: sigue
   sin estar). → El barrido sigue igual: lo de la dependencia era «no repitas sus mediciones», y su «antes» ya está.
   Nada nuevo de 2.3.1 está en TestFlight (el iPhone 14 tiene la build 1), así que **todo se prueba en Yala Dev**.
2. **TestFlight con la cuenta real: no se usa.** La build 1 no trae nada de lo que hay que probar; tocarla solo arriesga
   datos reales. → Cero datos `PRUEBA-` en la cuenta real.
3. **Dónde.** Simulador iPhone 17 Pro con `-uitest -uitest-seed-volumen` (3.100 registros, presupuestos, pagos,
   borradores, grupos y flujo de caja) para los flujos de los tirones; iPhone 14 con Yala Dev de `origin/2.3.1` contra
   staging, cuenta de pruebas `test@yala-app.pe` (nunca jur211296@gmail.com), para entrar, cerrar sesión y lo que pida un
   teléfono. En serie: nada se compila con el simulador encendido.
4. **Pruebas de interfaz (tope 30 min).** CI de 2.3.1 no corre XCUITest (card «2.3.1 y 2.4 no tienen nocturna de UI»),
   así que se corre una tanda de flujos críticos sobre la cabeza de 2.3.1, no las clases que ya corrió cada PR.
5. **Cards con PR mergeado y pruebas propias** (lotes B, C, F, L17, recarga en caliente, escapes, favoritos SE, pagos
   atrasados): pasan a done por §2 de la skill (test del flujo o edge case con test), sin repetir a mano.
6. **Tickets de `tickets/qa/`** quedan fuera del `toca:`: no se mueven aquí; se dice qué hacer con cada uno.
7. **Línea de la subida.** El campo de iCloud que falta no es un hallazgo de este barrido (ya tiene card y checkpoint),
   pero la subida final lo encontrará en su paso 4: se dice explícitamente en la línea «La subida final puede seguir».
