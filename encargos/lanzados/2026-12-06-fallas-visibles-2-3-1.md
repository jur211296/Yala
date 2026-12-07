Yala
# Fallas visibles de 2.3.1: «Crear mi primer grupo» que gira sin salida, el primer toque al «+» con el aviso de guardado y «Tu salud financiera» con texto al máximo
---
toca: Yala/Services/CloudSync/CloudSessionSignOut.swift, Yala/App/Logic/PrivateSignOutExportGateLogic.swift, Yala/App/Logic/GroupsGateLogic.swift, Yala/App/Views/SignOut/, Yala/App/Views/Shared/FABStackView.swift, Yala/App/Views/Transactions/SavedRecordNotice.swift, Yala/App/Logic/TransactionSaveFeedbackLogic.swift, Yala/App/Views/Panel/FinancialScoreCompactCard.swift, YalaUITests/Flows/TransactionFormDecided02UITests.swift, YalaUITests/FallasVisibles231/, YalaTests/FallasVisibles231/, tickets/backlog/2026-12-05-barrido-qa-2-3-1-tras-tirones.md, tickets/backlog/2026-12-06-barrido-qa-2-3-1-logo-y-flujo.md, tickets/backlog/plus-first-tap-misses-with-the-recurring-saved-notice.md, tickets/backlog/2026-12-06-fallas-visibles-2-3-1.md, tickets/done/
esfuerzo: high
cierre: cierra-sola
---

Pedido de Jürgen (6-dic, 23:04 Lima): «Encolemos todo lo que se necesite para cerrar 2.3.1». Este lote junta las tres fallas que se ven en la app y siguen abiertas en 2.3.1. Ninguna frena la build 4, que ya está en TestFlight; se arreglan para cerrar la versión.

## Contexto
- 2.3.1 ya tiene dentro Flujo de caja (#1358), el logo del catálogo en Modo Nube (#1359) y el barrido (#1360). La build 4 se subió a TestFlight el 6-dic a las 23:02.
- Cards del lote (tablero, versión 2.3.1): «Crear mi primer grupo» puede quedarse girando…, «El primer toque al «+» no abre su menú…», «Con texto al máximo, la tarjeta «Tu salud financiera»…». Léelas con `tablero ver <id>`; cada una trae contexto, siguiente paso y criterio de hecho.

## Qué se pide
1. **«Crear mi primer grupo» gira sin salida** (sección H1 de `tickets/backlog/2026-12-05-barrido-qa-2-3-1-tras-tirones.md`). En una instalación nueva: «Dividir gastos con amigos» › «Entrar con Google» › «Crear mi primer grupo». La pantalla de progreso giró más de 7 min sin pasar a «Ya casi está» ni al aviso de espera agotada, 1 de 3 veces. La copia a iCloud tiene tope de 45 s (`PrivateSignOutExportGateLogic.budgetSeconds`), así que el atasco está en otra fase de `CloudSessionSignOut`. Encuentra la fase (logs del subsistema `com.yala`, o una prueba que la simule) y dale a esa pantalla un techo con salida: termina en «Ya casi está», en el aviso de espera agotada o en un error con botón. Fíjalo con un test en `YalaTests/FallasVisibles231/`. Puedes usar el iPhone 14 por DeviceMCP **solo con Yala Dev** y cuentas de staging para reproducirlo; no toques el TestFlight.
2. **Primer toque al «+» con el aviso «Guardado · se repetirá cada mes»** (`tickets/backlog/plus-first-tap-misses-with-the-recurring-saved-notice.md`). `TransactionFormDecided02UITests/test_afterThreeRecords_thePlusTakesTheFirstTapWithTheNoticeVisible` cae 3 de 3 sobre 2.3.1 sin cambios. Mira el vídeo del `.xcresult` y decide si falla la prueba (punto de toque) o el producto (el «+» no recibe el primer toque con el aviso puesto). Arregla lo que sea y deja el caso verde.
3. **«Tu salud financiera» con texto al máximo** (H1 de `tickets/backlog/2026-12-06-barrido-qa-2-3-1-logo-y-flujo.md`, captura `docs/qa/barrido-2-3-1-logo-y-flujo/capturas/estres-01-panel-ax-max-oscuro.jpg`). Con tamaños de accesibilidad, apila anillo y texto en vertical (o da al texto el ancho entero) para que el título no se parta en sílabas. Capturas antes y después en el iPhone más pequeño y el más grande.
4. Textos: usa los que ya existen (por ejemplo los del aviso de espera agotada y los errores con botón de la puerta de Grupos). `Yala/Resources/` es de otro lote; si de verdad hace falta un texto nuevo, ticket y card, y lo dices en el cierre.
5. Mueve cada ticket resuelto a `tickets/done/` y deja las tres cards en done con un comentario, o con el motivo si algo queda.

Presupuesto de pruebas de interfaz:
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de
  bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma
  máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Máquina y dispositivos
- Max. Tienes permiso para un segundo simulador (tope 2 en la Max), para las capturas en el iPhone pequeño y el grande. Tienes permiso para el iPhone 14 por DeviceMCP solo con Yala Dev y cuentas de staging; no actualices ni abras el TestFlight (eso es solo de la sesión de verificación del logo).

## DATOS REALES SIN RASTRO (regla de Jürgen, obligatoria en el iPhone 14)
El iPhone 14 de QA tiene la cuenta REAL de Google de Jürgen, con sus datos reales en la nube.
- No modifiques ni borres ningún dato existente: registros, cuentas, presupuestos, pagos, categorías, ajustes.
- Datos de prueba solo si hace falta, siempre con el texto `PRUEBA-` al inicio. Antes de cerrar los borras todos y compruebas que no quedó ninguno. La lista de lo creado y borrado va en el cierre.
- Nunca crees nada en Compartido ni en grupos.
- Nunca cierres sesión, fuerces restaurar, desinstales ni reinstales el TestFlight.
- En Yala Dev nunca entres con la cuenta de Jürgen; usa las cuentas de prueba de staging (`test@yala-app.pe`).
- El teléfono personal de Jürgen («iPhone de Jurgen», 18 Pro Max) no se usa nunca.
- Candado del iPhone 14: `python3 ~/.claude/hooks/candado_dispositivo.py estado`. Si está ocupado, sigue con otra cosa o con el simulador; no reintentes en bucle.

## Qué NO hay que tocar
- Solo lo de `toca:`. Nada de Flujo de caja, logo, Bandeja ni la web. Si la causa de una falla está fuera de `toca:`, ticket y card nuevos, y lo dices en el cierre.

## Cómo se sabe que está bien
- La pantalla de la puerta de Grupos nunca gira sin salida, fijado con un test.
- El caso del «+» en verde en el simulador.
- El título de la tarjeta se lee sin cortes con el texto de accesibilidad más grande, en el iPhone más pequeño y en el más grande, con capturas.
- Un PR contra 2.3.1 en auto-merge con solo lo de `toca:`; cierra sin esperar el CI.

## Cómo trabajar (común a los lotes de cierre de 2.3.1)
- Base y PR a `2.3.1`. Trabaja en tu worktree; no hagas checkout en ~/Yala ni toques sus `.ckdb` sin commitear.
- Pipeline serial: limpiar (simuladores muertos, DerivedData de sesiones cerradas y cachés de XcodeBuildMCP de worktrees que ya no existen) → build con `xcodebuild -jobs 2` sin simulador encendido → encender → probar → apagar y borrar los datos del simulador. Antes de compilar mira la carga: si otra sesión compila en la misma máquina, espera en tramos cortos con aviso.
- DerivedData y cachés: al arrancar y al cerrar borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar. No toques los de una sesión viva. Si el borrado falla, dilo en el cierre.
- Gate después del CI del PR anterior: justo antes del gate mira si el PR anterior a 2.3.1 sigue en CI. Si sigue, espera a que entre y rebasa una sola vez, con el simulador apagado. Si 2.3.1 no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el simulador van después de ese rebase, una sola vez.
- Tests nuevos en la subcarpeta propia que dice `toca:`. Cada ticket nuevo es un archivo en `tickets/backlog/` con su nombre, y cada ticket nuevo lleva card en el tablero (crea la card o enlaza la que ya exista; `tablero listar --proyecto Yala --version 2.3.1`).
- Toma el turno de merge con `turno_merge.py`. Commits y PR sin firma de IA. Deja el PR en auto-merge y cierra sin esperar el CI. Nunca «mergea si está verde».
- No te saltes pasos ni inventes accesos o credenciales: si te falta algo, `preguntar-bot`.
- Ningún despliegue desde la sesión (servidor, Supabase, CloudKit, Worker, Sentry, App Store Connect, Vercel). Si un arreglo necesita uno, deja en el cierre una línea «Despliegue para Dan: …» con el comando exacto, y el código que lo necesita queda detrás de lo que ya hay, sin romper nada si no se despliega.
- Entrega: artifact visual de Claude (no Markdown, PDF ni texto plano), con antes y después de cada punto, capturas cuando se ve, y lo que queda para Jürgen. Capturas en `capturas/` del worktree (`antes.png`, `despues.png`) con sus rutas en el resumen.

## Cierre
Cierra sola con `/cerrar-total`. El cierre incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (con motivo, o «Nada»), y por cada card del lote: hecha, o qué falta y por qué. Al cerrar, apaga y limpia los simuladores que usaste.

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

Ficheros previstos: `CloudSessionSignOut.swift`, `GroupsGateLogic.swift`, `FinancialScoreCompactCard.swift`, el del «+»
según el vídeo, tests en `YalaTests/FallasVisibles231/`, los tres tickets y sus cards.

1. **H1 · dónde va el techo.** Sin logs del intento atascado, la fase no se puede señalar con certeza. Medido en el
   código: en `.working` hay esperas sin techo efectivo (el desregistro del token de avisos espera a todas sus tareas
   aunque venza su plazo; un ciclo de red de Grupos no tiene tope; el tope de 45 s de la subida se mira solo entre
   intentos). → Techo en el COORDINADOR (`CloudSessionSignOut`) para la vuelta al neutro de la puerta, antes del arm:
   pasado el techo, `.blocked(.transient)` (aviso con «Volver» que la puerta ya tiene) y la corrida abandonada no arma
   nada. Solo para la puerta: Ajustes y la hoja del Apple ID no cambian.
2. **Techo: 180 s.** Por encima de la suma de los techos legítimos (quiescencia 60 s + subida 45 s + copia 45 s), para no
   cortar una corrida sana; muy por debajo de los 7 min medidos.
3. **Tras el arm (cambio de almacén en caliente y su re-arranque) no se toca**: su salida vive en `ContentView` y en la
   puerta, fuera de `toca:`. Si queda un hueco ahí, ticket y card.
4. **El test reproduce un atasco real del camino**, el desregistro del token que no vuelve, con los seams estáticos de
   `PushTokenSignOutSeam`; sin red.
5. **Textos**: ninguno nuevo; el aviso es el de `.transient` que ya existe.
6. **«+»**: decidir por el vídeo del `.xcresult`; si es la prueba, se arregla el punto de toque; si es el producto, el
   arreglo mínimo en `FABStackView`/aviso.
7. **«Tu salud financiera»**: con tamaños de accesibilidad, anillo arriba y texto a todo el ancho (`if
   dynamicTypeSize.isAccessibilitySize`); a tamaño normal, el `HStack` de siempre, sin cambios.
