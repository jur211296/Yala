Yala
# Barrido QA de 2.4 antes de la build 3: lo que entró desde la build 2 (mascota Yala IA, Bandeja, vaciar datos, volver a iCloud, importar y exportar, invitaciones)
---
toca: docs/qa/barrido-2-4-build-3/, YalaUITests/BarridoQA24/Build3/, tickets/backlog/2026-12-15-barrido-qa-2-4-build-3-hallazgos.md, tickets/done/2026-12-15-barrido-qa-2-4-build-3-hecho.md
cierre: cierra-sola
esfuerzo: high
card: YAL-467
escrito: 2026-12-15
pruebas-ui: si
pruebas-pesadas: si
---

Escrito el 15-dic 2026 (Lima), en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Jürgen autorizó encolarlo el 15-dic a las 16:16 (en chat: «mete un barrido, luego un testflight y luego encola todos los lotes ya armados y todos los bugs sueltos medios»). Esta es la primera de dos sesiones: el barrido. La subida (`Yala/subida-testflight-2-4-build-3`, card YAL-468) va detrás en la cola y lee su informe. Usa la skill /barrido-qa. Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». card YAL-467, https://linear.app/yala-pe/issue/YAL-467.

El barrido cubre **lo que haya en origin/2.4 cuando arranque**, ya mergeado. No espera a nadie. No es un barrido de la app entera: los de la build 1 y la build 2 (`docs/qa/barrido-2-4-build-1/`, `docs/qa/barrido-2-4-build-2/`) ya la recorrieron. Este se centra en **lo que entró desde la build 2** y en volver a mirar lo que esos cambios pudieron romper.

## Paso 0 · qué código se barre (sin esperar a nadie)
1. `git fetch`. Trabaja sobre `origin/2.4` actual en tu worktree (no hagas checkout en ~/Yala). Anota el commit exacto que mides: la subida lo usa.
2. Inventario real de lo nuevo: `git log --first-parent 903d6892e..origin/2.4` (903d6892e es la base que se archivó como build 2, más su commit de versión cff135ef2e). Hoy son los PR #1468 en adelante; saca la lista real del log.
3. Al encolar esto seguían en la cola o abiertos: la mascota en la Bandeja (`mascota-construir-bandeja`), el aviso del pago automático que sale negro (`aviso-pago-automatico-vista-negra`), la Bandeja como transferencia (PR #1486) y los PR de la mascota #1492, #1493, #1494, #1496, #1497, y #1498 (el aviso abre la Bandeja). Comprueba con `git merge-base --is-ancestor` cuáles ya están dentro. **No esperes el CI ni el merge de ningún PR.** Lo que no esté dentro no se barre: anótalo con su PR en el informe y en «Saltado o asumido sin preguntar» como «no entra en la build 3».
4. Candado del iPhone 14: `python3 ~/.claude/hooks/candado_dispositivo.py estado`.

## Contexto: lo nuevo desde la build 2 (lo que se barre)
- **Mascota Yala IA**: la Gota como componente y el (i) de ayuda (#1487), en Grupos (#1489), en el permiso de avisos y los tutoriales (#1490), en la bienvenida, Primeros pasos y el primer registro (#1491), junto al logo en las Live Activities (#1495, con el arreglo de la isla expandida que se cortaba), y las piezas que hayan entrado después.
- **Bandeja**: chip «Avisos» con lista por día y franja «Por vencer» y sus textos en 16 idiomas (#1476, #1477), avisos de grupo con su tipo (#1475), «te pagó» con su tipo y Apple Pay en pausa sin aviso (#1482), el mismo gasto de grupo que salía dos veces en Pendientes (#1481).
- **Datos y nube**: vaciar datos sin restos (#1483), volver a iCloud sin restos (#1480), pantallas que ya no dicen «sin datos» cuando falla una lectura y avisos de presupuesto contra tu regla (#1485).
- **Importar y exportar** (lote L20, #1472) e **invitaciones de grupos que no se pierden** (lote L24b, #1473).
- Pruebas viejas en rojo que volvieron a verde (#1488): no se repiten a mano.
- Hallazgos del barrido de la build 2 que decían «arreglado»: vuelve a probarlos (`docs/qa/barrido-2-4-build-2/informe.md`).
- Cards de 2.4: `tablero listar --proyecto Yala --version 2.4`. Hallazgos ya abiertos: `python3 ~/.claude/scripts/hallazgos.py leer --dueno frank --todos`. No dupliques cards ni PR.

## Qué se pide
1. **Orden de las pruebas** (regla de Jürgen): primero todo lo que se pueda en **Yala Dev** (staging) y en simulador; después lo de un solo dispositivo con **TestFlight en el iPhone 14 de QA**; al final lo de dos dispositivos.
2. **Recorrido en Yala Dev y simulador**, con datos realistas, iPhone chico y grande, claro y oscuro, es-419, en, pt-BR y ja en lo que cambió, y texto grande (XXL) en lo nuevo: la mascota en cada lugar donde entró (que no tape nada, que no se corte, que respete Reducir movimiento), la Bandeja (chip «Avisos», Pendientes sin duplicados, «te pagó», avisos de grupo), vaciar datos y volver a iCloud en sus casos de borde, importar y exportar (vista previa, Excel, PDF), invitaciones de grupos sin red y con fallo pasajero, y la Live Activity con el logo y la isla expandida. Regresión corta de lo que sigue funcionando: entrada, Panel, Registros, Presupuestos, Pagos planificados, Planificación, Ajustes, exportar, volver del fondo. Lo que una prueba automática en verde cubre no se repite a mano, pero se mira una vez.
3. **iPhone 14 con TestFlight** (segundo bloque): comprueba en solo lectura qué versión y build trae instaladas (no actualices nada). Lo que esa build no traiga no se prueba ahí: queda para después de la subida. Solo regresiones que el simulador no reproduce (cuenta real, widgets, avisos).
4. **Dos dispositivos** (último bloque): cuentas de staging, Compartido y grupos (solo staging), invitaciones y la sincronización de la Nube tras vaciar o volver a iCloud. Lo que no se pueda reproducir queda para Jürgen con un guion de 3 a 5 pasos.
5. **Cards «in qa» de 2.4** que puedas probar tú: con evidencia, coméntalas. A Jürgen solo lo que exige una persona.
6. **Ante un fallo grave**: mídelo **antes de decidir**: contra la versión publicada (la de la App Store; averigua cuál con `asc`) y contra la build 2 de 2.4. Anota si viene de antes o entra desde la build 2 y con qué PR. Si ya estaba en la publicada o en la build 2, no frena por sí solo; si es nuevo, lo decides con la medición a la vista. **Un bug grande no se arregla dentro del barrido**: se registra como card (punto 8).
7. **Arreglos**: solo los **menores** (hasta unos 3 archivos y 60 líneas, sin servidor, sin esquema, sin tocar lo que otra sesión viva declara en su `toca:`; míralo en `python3 ~/.claude/scripts/coordinador.py estado`) van **en el mismo PR**, con su prueba filtrada y la lista de archivos tocados en el cuerpo del PR. Si un arreglo menor deja la app distinta a lo que mediste, vuelve a probar esa área.
8. **Cada hallazgo no arreglado**: card propia en el backlog de 2.4 (`tablero crear --proyecto Yala --version 2.4 --cierre cierra-sola --relacionada-con YAL-467 --agente frank`) con gravedad y nota de **si frena la subida**; enlazada en el ticket y en el artifact. Un solo ticket de hallazgos, `tickets/backlog/2026-12-15-barrido-qa-2-4-build-3-hallazgos.md`, con una sección por hallazgo; la nota de cierre va aparte en `tickets/done/2026-12-15-barrido-qa-2-4-build-3-hecho.md`.
9. Si un flujo determinista nuevo merece fijarse, una prueba en `YalaUITests/BarridoQA24/Build3/`; si no, la carpeta no se crea y lo dices.
10. Informe en `docs/qa/barrido-2-4-build-3/informe.md` con el commit medido, y una línea explícita: «La subida puede seguir: sí/no, porque…». Si hay `BLOQUEANTE:` o un hallazgo grave sin resolver que viene de 2.4, «no». Un despliegue pendiente de Dan no es «no» por sí solo: lo mide la subida.

## Cómo se sabe que está bien
- Informe en `docs/qa/barrido-2-4-build-3/` con el commit medido, ticket de hallazgos, card de cada hallazgo enlazada con si frena la subida, artifact visual enlazado y la línea «La subida puede seguir: sí/no». Cero datos `PRUEBA-` en la cuenta real al cerrar.
- Un PR contra 2.4 en auto-merge, con la lista de archivos tocados; cierra sin esperar el CI.

## Qué NO hay que tocar
- Fuera de `toca:` solo los arreglos menores del punto 7, con su lista en el PR. Nada de subir builds ni de versión: eso es de la subida.
- Datos reales de Jürgen: no se tocan. Nada en el esquema de iCloud de producción (el esquema va solo a Development; un despliegue a producción solo lo hace Dan con autorización).
- iPhone 14 de QA (cuenta real de Jürgen con TestFlight): no modificar datos existentes; datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar (la lista de lo creado y borrado va en el cierre); nada en Compartido ni en grupos; no cerrar sesión, no forzar restaurar, no desinstalar, reinstalar ni actualizar TestFlight; no conectar ni desconectar integraciones reales; ningún pago real.
- Nunca instales un build Debug sobre el Yala de TestFlight del iPhone 14: solo Debug-Dev. Nunca el iPhone 18 Pro Max personal de Jürgen.
- Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Contraseñas y códigos nunca van a un chat ni a un archivo.
- Nada de producción, App Store Connect, despliegues de gateway, web o Supabase: si algo necesita despliegue, queda anotado para Dan en el cierre.
- Nunca declares ni toques Yala/, YalaTests/, YalaUITests/ ni tickets/ enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.

## Pruebas y dispositivos
- La máquina la asigna el coordinador (pruebas pesadas: prefiere la Max). Pipeline serial: `xcodebuild build-for-testing -jobs 2` sin simulador encendido, con el simulador por su id y `-derivedDataPath` propio; después enciende, corre cada tanda filtrada con `test-without-building -only-testing:…` y apaga. Recompila solo si cambia el código.
- Pruebas de interfaz: solo las de este barrido y las de lo nuevo; si una falla 2 veces por timeout, anótala como inestable y sigue; ninguna espera de más de 3 min sin avance; la suite completa no se corre.
- Permiso explícito para un segundo simulador (tope 2 en la Max, 1 en la Mini) o para el iPhone 14 de QA por DeviceMCP, solo con Debug-Dev y con las reglas de arriba. Si el iPhone 14 está ocupado, sigue con otra cosa; no reintentes en bucle.
- Al arrancar y al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Entrega
- Artifact visual de Claude (no Markdown, PDF ni texto plano) con lo probado por área, hallazgos con captura, gravedad, medición contra la publicada, si frenan la subida, arreglos hechos en el PR, cards creadas, lo que no entró en la build y lo que queda para Jürgen. El cierre lo enlaza.
- Tickets: el de hallazgos en backlog y la nota en done (punto 8), con card YAL-467, https://linear.app/yala-pe/issue/YAL-467.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción más robusta y lo anotas. Ninguna sesión inventa diseño: lo que no esté decidido queda como propuesta en el artifact y en «Decidido sin consultar».
- Si algo de este encargo contradice un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación en una card nueva en «lista para lanzar» para que Frank la encole.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- No toques los `.ckdb` sin commitear de ~/Yala.
- Termina con /cerrar-total.

---

## Paso 0 — decisiones (resueltas en autónomo, modo semi, «nadie contesta»)

- **D0 · Commit que se barre** → `21d270b28` (PR #1468 a #1495 mergeados). Los ocho PR abiertos (#1486, #1492, #1493, #1494, #1496, #1497, #1498, #1499) no están dentro: no se barren y no se esperan.
- **D1 · Cómo se recorre** → primero las suites de lo nuevo ya escritas (unitarias y XCUITest filtradas); después, a mano con `simctl` y `axe` sobre Yala Dev, con capturas, en el 17 Pro y el SE. El tope de 30 min cuenta solo XCUITest.
- **D2 · Simuladores** → uno encendido a la vez, por id. Los que ya existían en la Max no se borran (no son de esta sesión); lo creado aquí, sí.
- **D3 · iPhone 14** → solo lectura de la build instalada y del Panel. No se instala nada en él salvo necesidad, y solo `Debug-Dev`.
- **D4 · Dos dispositivos** → la sesión no tiene la contraseña de staging: guion para Jürgen, como en los barridos anteriores.
- **D5 · Arreglos** → solo menores y fuera del `toca:` de las dos sesiones vivas (`mascota-construir-bandeja`, `aviso-pago-automatico-vista-negra`).
