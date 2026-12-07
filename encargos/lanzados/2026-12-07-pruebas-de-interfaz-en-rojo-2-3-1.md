Yala
# Pruebas de interfaz en rojo en 2.3.1: salir de la sesión, modo de uso, calendario de pagos y tope del monto
---
toca: YalaUITests/Flows/UsageModeUITests.swift, YalaUITests/SignOutAndSameEmail/SignOutProgressScreenUITests.swift, YalaUITests/CalendarioPagosOpcionA/, YalaUITests/FlujoLimitesPagosYMoneda/, YalaUITests/FlujoCambiarLimite/, YalaUITests/Flows/CreditCardStatementUITests.swift, YalaUITests/Flows/SiriIntentsUITests.swift, YalaUITests/Flows/FlujoNecesariasLote08UITests.swift, YalaUITests/Flows/ArchivedAccountKeepsHistoryUITests.swift, YalaUITests/Finde23ProductoDecidido/, YalaUITests/TextosGrandesTendenciasYAproximados/TextosGrandesRegresionUITests.swift, Yala/App/ViewModels/PanelViewModel.swift, YalaUITests/RojosUI231/, qa/cuarentena.json, tickets/backlog/2026-12-05-usage-mode-uitests-panel-sin-registro-sembrado.md, tickets/backlog/2026-12-06-pruebas-de-interfaz-en-rojo-2-3-1.md, tickets/done/
esfuerzo: high
cierre: cierra-sola
---

Pedido de Jürgen (6-dic, 23:04 Lima): «Encolemos todo lo que se necesite para cerrar 2.3.1». Este lote deja en verde, o en la cuarentena con su porqué, las pruebas de interfaz que siguen en rojo en 2.3.1.

## Contexto
- Cards del lote (tablero, versión 2.3.1): «Pruebas de interfaz en rojo en 2.3.1: 7 de 14 tandas (salir de la sesión, modo de uso, calendario de pagos, tope del monto)» y «UsageModeUITests: el Panel no enseña el registro sembrado de hoy (rojo en 2.3.1)». Léelas con `tablero ver <id>`.
- La corrida de referencia es https://github.com/jur211296/Yala/actions/runs/47475783671 (HEAD 17e5f0c, 5-dic): tandas 3, 4, 5, 7, 9, 10 y 13 en rojo; 1, 2, 6 y 14 con cuelgues que pasaron al repetir. Desde entonces entraron varios PR a 2.3.1 (#1346 arregló cinco pruebas que mentían). La lista de casos de un barrido anterior está en `tickets/done/2026-12-01-ui-en-rojo-nueve-tandas-2-3.md`.
- UsageModeUITests: dos casos caen en «el Panel no enseñó los registros sembrados». Sospecha sin medir: #1334 (`PaginaOcultaEspera` en `PanelViewModel`). Siguiente paso de la card: correr `UsageModeUITests` en el commit anterior a #1334 para confirmar el origen.

## Qué se pide
1. **Primero mide**: busca la última corrida de UI sobre 2.3.1 (nocturna o `workflow_dispatch`) y lista qué casos siguen en rojo hoy. Lo que ya pasa en verde, se anota y no se toca.
2. Por cada familia que siga en rojo (salir de la sesión, modo de uso, calendario de pagos, tope del monto, y las demás de la lista), decide si falla la prueba o el producto. Si es la prueba, arréglala. Si es el producto y el arreglo cae en `toca:` (por ejemplo `PanelViewModel` para el modo de uso), arréglalo con su test. Si cae fuera de `toca:`, ticket y card nuevos, y el caso a `qa/cuarentena.json` con dueño, ticket y motivo.
3. Los cuelgues que pasaron al repetir (tandas 1, 2, 6 y 14): si se pueden atribuir a un caso, cuarentena con ticket; si no, anotado.
4. Pruebas nuevas que fijen un arreglo van en `YalaUITests/RojosUI231/`.
5. Las dos cards en done con comentario, o con lo que queda y por qué.

Presupuesto de pruebas de interfaz:
- Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
- Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
- Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
- Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de
  bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
- Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma
  máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

## Máquina y dispositivos
- Max. Tienes permiso para un segundo simulador (tope 2 en la Max) para correr dos tandas en paralelo, solo si la carga lo permite. No uses el iPhone 14.

## Qué NO hay que tocar
- Solo lo de `toca:`. No toques `YalaUITests/Flows/TransactionFormDecided02UITests.swift` ni `YalaUITests/Flows/WelcomeFirstGroupCloseUITests.swift` (son del lote de fallas visibles). Nada de `.github/workflows/`.

## Cómo se sabe que está bien
- Cada caso que estaba en rojo queda verde, o en la cuarentena con dueño, ticket y motivo, y el informe dice cuál y por qué.
- Los tres casos de UsageModeUITests pasan en 2.3.1, o queda medido el origen con ticket.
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

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, modo nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Qué corrida cuenta como «hoy»?** → La `workflow_dispatch` de UI sobre `c2f11d70c` (run 47738920222, lanzada el 6-dic 21:56 Lima), que tiene el código de producto de la base actual (lo que entró después es docs y número de build). No se repite la suite en local para medir.
Por qué: es gratis, ya está corriendo y cubre las 14 tandas. Alternativa descartada: correr la suite entera en local (se come los 30 min del presupuesto).

**D2 · Arreglo de PRUEBA en un fichero fuera de `toca:`** → No se toca: cuarentena con dueño, ticket (el que ya exista o uno nuevo) y card, con el arreglo propuesto escrito en el ticket.
Por qué: el encargo dice «solo lo de `toca:`» y en nocturno no hay a quién consultar. Alternativa descartada: arreglarlo igual por ser de pocas líneas (`feedback_una_linea_fuera_del_toca`: eso se consulta).

**D3 · Familia «salir de la sesión» (cuatro casos con la app sin responder a la prueba durante la espera de iCloud)** → Se mide una vez en local con una muestra del hilo principal. Si el hilo está ocupado por la app, es producto fuera de `toca:` (CloudSync): ticket + card + cuarentena de los cuatro, también el de `SignOutProgressScreenUITests`, que está en `toca:` pero cuyo rojo no es de la prueba.
Por qué: tocar el contador de cambios pendientes del cierre de sesión es lógica cara de nube, fuera del encargo. Alternativa descartada: alargar esperas en la prueba (taparía un congelamiento real).

**D4 · Modo de uso (`UsageModeUITests`)** → Pasa en la corrida de hoy (3/3 a la primera); no se biseca el origen contra el PR de páginas ocultas. Card y ticket a done con esa medida; `PanelViewModel` no se toca.
Por qué: la card se cierra «cuando los tres casos pasan en 2.3.1», y pasan. Alternativa descartada: bisecar algo que ya no falla.

**D5 · Límite «solo este mes» (`FlujoCambiarLimiteUITests`)** → Se arregla la prueba (borrar el campo tecla a tecla esperando cada cambio) y se queda en la cuarentena con el motivo al día hasta que la nocturna la dé verde.
Por qué: el campo reformatea con cada tecla y pierde las que llegan en medio (regla medida en `swiftui-ds.md`); en local no se reproduce la carga del runner. Alternativa descartada: sacarla de la cuarentena sin verla verde en el CI.

**D6 · Calendario de pagos** → Se mide en local antes de decidir prueba o producto; si es la prueba, se arregla aquí (está en `toca:`).

**D7 · Cuelgues rescatados al repetir** → Si el caso vuelve a colgarse en la corrida de hoy, cuarentena con ticket; si no, se anota. `TransactionFormDecided02UITests` no entra en la cuarentena desde aquí: es del lote de fallas visibles.
Por qué: no pisar a otra sesión. 

**D8 · Simulador** → Uno solo, pese al permiso de un segundo.
Por qué: lo que corre en local es poco y en serie; dos simuladores duplican la carga para nada.

**D9 · Pruebas nuevas en `YalaUITests/RojosUI231/`** → Solo si entra un arreglo de producto que fijar. Los arreglos de prueba no llevan prueba nueva.

**D10 · Tickets** → El del lote, `tickets/done/2026-12-06-pruebas-de-interfaz-en-rojo-2-3-1.md`, con la tabla caso por caso; el de modo de uso pasa a `done`; uno nuevo por familia que quede en cuarentena sin ticket vivo.
