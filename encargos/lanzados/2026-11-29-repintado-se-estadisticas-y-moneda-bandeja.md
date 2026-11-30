Yala
# Nuevo registro quieto con el teclado en el iPhone SE y dos ⌫ rápidos que borran bien, Estadísticas que no recalcula de más con la sincronización y cargos en otra moneda que la Bandeja une o pregunta
---
toca: Yala/App/Views/Transactions/NewTransactionView.swift,Yala/App/ViewModels/NewTransactionViewModel.swift,Yala/App/Views/Transactions/Components/NuevoRegistroB1Pieces.swift,Yala/App/ViewModels/StatisticsViewModel.swift,Yala/App/Views/Statistics/Components/StatisticsPageMemory.swift,Yala/App/Views/Statistics/CategoriesTabView.swift,Yala/App/Logic/InboxMatchLogic.swift,Yala/App/Logic/BandejaPlanificadoMatchLogic.swift,Yala/App/Services/InboxArrivalJoin.swift,Yala/App/Services/InboxPlannedJoin.swift,Yala/App/ViewModels/InboxViewModel.swift,YalaTests/RepintadoSEEstadisticasYMonedaBandeja/,YalaUITests/RepintadoSEEstadisticasYMonedaBandeja/,tickets/backlog/2026-11-29-repintado-se-estadisticas-y-moneda-bandeja.md,tickets/done/2026-11-29-repintado-se-estadisticas-y-moneda-bandeja.md
esfuerzo: high
cierre: cierra-sola
release: no
pruebas-ui: si
depende: Yala/textos-grandes-panel-y-registro, Yala/robustez-avisos-y-correo
---

## Contexto

Cuatro pendientes de 2.3 que salieron en cierres recientes: «Compartido estándar» (PR #1232, 29-nov), «Estadísticas: fluidez del scroll y chips» (PR #1151, 24-nov), «Bandeja: casar con planificados» (PR #1170, 25-nov) y la sesión «Robustez de avisos y correo» (29-nov), todos con su código ya en `2.3`. Jürgen autorizó encolarlo el 29-nov-2026 a las 14:05 Lima («Encola todo lo que haya»). Son independientes: haz uno por commit. Dos son de rendimiento: mide antes de cambiar y deja la medida de antes y después.

Esperas a `Yala/textos-grandes-panel-y-registro` (toca `NewTransactionView.swift` y `NuevoRegistroB1Pieces.swift`) y a `Yala/robustez-avisos-y-correo` (toca `NewTransactionViewModel.swift`): arrancas sobre `2.3` con los dos ya mergeados.

Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Que se pide

1. **Nuevo registro se repinta sin parar con el teclado en el iPhone SE.** En el SE, con el teclado abierto, Nuevo registro se repinta sin parar (81 fotogramas en 8 s, también sin el cambio de Compartido). Por eso las pruebas de interfaz ahí tardan 60 s por paso: la app nunca avisa que está quieta. Mide primero qué invalida el cuerpo (por ejemplo `Self._printChanges()` o Instruments/`sample` en el simulador SE), encuentra la causa (una geometría o un estado que cambia en bucle con el teclado, una animación que no termina…) y córtala de raíz, sin tapar el síntoma. Después: con el teclado abierto y sin tocar nada, ningún repintado sin causa, y una prueba de interfaz del SE en Nuevo registro sin las esperas de 60 s. Card: «En el iPhone SE, Nuevo registro con el teclado abierto se repinta sin parar (81 fotogramas en 8 s)» (`tablero-en-el-iphone-se-nuevo-registro-con-el-te-h9zv`).
2. **Dos ⌫ rápidos sobre «1,049,500».** En el monto de Nuevo registro, dos ⌫ seguidos sobre «1,049,500» a veces dejan «104,950» en vez de «10,495» (falla 1 de cada 3 veces). La causa es `reformatAmountKeepingCaret` en el `onChange` de `NewTransactionView.swift`: el segundo borrado llega antes de que termine el reformateo del primero. La sesión «Robustez de avisos y correo» deja el diagnóstico en un ticket de `tickets/backlog/` (búscalo con `git grep -l reformatAmountKeepingCaret tickets/backlog`); léelo y enlázalo desde tu ticket. Arréglalo para que cada ⌫ cuente siempre, también al borrar con la coma de miles y con decimales, sin que el cursor retroceda (no rompas `AmountInputHelper.caretOffset(afterReformatting:…)` del PR #1226). Prueba: 20 corridas de la ráfaga, 20 de 20 en verde.
3. **Estadísticas podría recalcular de más con la sincronización.** La firma de las páginas de Estadísticas (`StatisticsPageMemory`) cuenta cualquier guardado de SwiftData: en un teléfono con sincronización activa, volver a Resumen o Distribución podría recalcular todo más seguido que en el simulador. Mídelo primero en el iPhone 14 por Device MCP con la sincronización activa (o, si está ocupado, en el simulador simulando guardados de la nube): cuántas veces recalcula al volver sin cambios reales. Si no recalcula de más, no cambies código: deja la medida en el ticket. Si sí, que la firma solo cambie con guardados que afecten lo que la página lee, con prueba.
4. **Cargo en otra moneda en la Bandeja.** Cuando llega un cargo en otra moneda (correo del banco, Apple Pay, aviso), la Bandeja no lo une solo con un registro ni te pregunta, como sí hace con la misma moneda. Conviértelo al llegar con la tasa de esa fecha y úsalo en el emparejador de registros (`InboxMatchLogic`/`InboxArrivalJoin`) igual que el de planificados (`BandejaPlanificadoMatchLogic` ya acepta «otra moneda convertida»): si casa claro, se une; si hay duda, se pregunta con la misma tarjeta de siempre. Si la tasa es aproximada, se pregunta en vez de unir solo. Prueba unitaria con un cargo en USD contra un registro en PEN (casa, duda y no casa).

Pruebas unitarias en `YalaTests/RepintadoSEEstadisticasYMonedaBandeja/` y de interfaz en `YalaUITests/RepintadoSEEstadisticasYMonedaBandeja/`.

Presupuesto de pruebas de interfaz:
  - Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
  - Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
  - Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
  - Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
  - Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

Dispositivos: tienes permiso para usar un segundo simulador si corres en la Max, o el iPhone 14 por Device MCP (candado de flota: si dice que está ocupado, sigue con el simulador y no reintentes en bucle). Para el punto 1 usa un simulador iPhone SE. Pipeline serial en la Mini: limpiar → build con `xcodebuild -jobs 2` sin simulador booteado → bootear uno → tests → apagarlo.

Gate: arrancas sobre `origin/2.3`. Justo antes del gate, mira si el PR anterior sigue en CI. Si sigue, espera a que entre y rebasa una sola vez, con el simulador apagado. Si `2.3` no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el simulador van después de ese rebase, una sola vez.

DerivedData y cachés: al arrancar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen. No toques las de otra sesión viva.

Capturas: sin cambio visible no hacen falta. Deja en el ticket la medida de antes y después de los puntos 1 y 3 (fotogramas o recálculos por segundo y cómo se midió).

Ticket: crea `tickets/backlog/2026-11-29-repintado-se-estadisticas-y-moneda-bandeja.md` al empezar y muévelo a `tickets/done/` al terminar. En el tablero, mueve a done la card del punto 1 con una nota que enlace el PR (`tablero mover … --agente frank`).

Cierre: commits y PR sin firma de IA (sin «Co-Authored-By», sin «Generated with»). PR contra `2.3` en auto-merge. Espera como mucho unos 5 minutos por si hay choques, y cierra sin esperar el CI ni el merge. Cierra sola con `/cerrar-total`: apaga y borra los simuladores que usaste, suelta el iPhone 14 si lo tomaste y no dejes basura de build. Si algo necesita a Jürgen para seguir, márcalo con `BLOQUEANTE:` en «Necesita de ti». El cierre lleva «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada uno con motivo o «Nada».

## Que NO hay que tocar

- Nada fuera del `toca:`. Ni `Yala/Resources/` ni carpetas enteras de `Yala/`, `YalaTests/` o `tickets/`.
- `Yala/Utils/AmountInputHelper.swift` (lo lleva `Yala/resumen-aproximados-y-estabilidad`): si el arreglo del punto 2 lo necesita, anótalo en «Necesita de ti» en vez de tocarlo.
- El diseño de Nuevo registro, de Estadísticas y de la Bandeja: solo rendimiento, borrado y emparejado.
- El ticket de la sesión de robustez: solo se lee y se enlaza.

## Como se sabe que esta bien

- En el SE, Nuevo registro con el teclado abierto queda quieto (medida de antes y después) y sus pruebas de interfaz ya no esperan 60 s por paso.
- Dos ⌫ rápidos sobre «1,049,500» dejan «10,495» 20 de 20 veces.
- Estadísticas: medida en el ticket y, si recalculaba de más, ya no lo hace (con prueba).
- Un cargo en otra moneda se une solo o se pregunta en la Bandeja, con prueba.
- Build verde y pruebas nuevas en verde.

## Paso 0 — decisiones (resueltas en semi por Frank; la de producto, consultada)

1. **¿Esperar a «Robustez de avisos y correo»?** No. Su PR sigue abierto con CI rojo y, medido, no toca ningún fichero
   del `toca:`. Su ticket de los dos ⌫ se lee de su rama y se enlaza.
2. **Orden y commits:** uno por punto, 2 → 4 → 3 → 1 (de lo acotado a lo que más simulador pide).
3. **Punto 2, dónde va la función pura:** junto al formulario (`NewTransactionViewModel.swift`), sin tocar
   `AmountInputHelper.swift`; reusa `caretOffset(afterReformatting:…)` tal cual. El cursor sale del cambio entre el valor
   anterior y el nuevo, no de `amountSelection`. Antes de cambiar, se instrumenta la ráfaga para saber cuál es el ⌫ que
   se pierde.
4. **Punto 4, conversor:** medido, ningún llamador del emparejador le pasa tasas; se cablea con la tasa del día del cargo
   (`CurrencyConverter.convertChecked`) en los cuatro sitios. **Si con tasa exacta se une solo** choca con la regla del
   24-nov («otra moneda, como mucho dudosa»): se consulta a Jürgen (opción A recomendada: une con tasa exacta y ≤1 %;
   B: siempre pregunta). Con tasa aproximada, siempre pregunta.
5. **Puntos 1 y 3:** se mide antes de tocar. En el 3, si no recalcula de más, sin código y con la medida en el ticket.
6. **Pruebas de interfaz:** solo las de Nuevo registro (SE y ráfaga) y, si hay cambio en Estadísticas, las suyas; tope 30 min.
7. **Respuesta de Jürgen al punto 4 (29-nov, 18:05): opción A.** Se une solo si la tasa es la exacta de ese día, la
   diferencia es de 1 % o menos y casan cuenta, hora y comercio; hasta 4 %, o con tasa aproximada, pregunta con «¿Es el
   mismo gasto?». Sustituye solo la parte de otra moneda de la regla del 24-nov.
8. **Punto 2, al medir (29-nov, 20:50):** el ⌫ se pierde en el hueco de 14 ms entre el `onChange` y el empuje del texto
   al campo. Los dos arreglos posibles desde SwiftUI rompieron la escritura en sus pruebas; el de raíz es un `UITextField`
   que formatee en el mismo toque, que cambia la pieza del monto entera. Se revierte el punto 2 (el monto queda como
   estaba) y va a «Necesita de ti» como decisión.
9. **Punto 3, permiso (Jürgen vía bot, 29-nov):** opción A, una línea en `DetailContainerView.swift`.
