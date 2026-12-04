Yala
# «Dividir una boleta» más clara: «Personalizado», textos con la voz de marca, dictar el reparto con IA que cruza foto, voz y texto, propina editable que suma bien, propinas en % o monto y scroll fluido en la revisión
---
toca: Yala/App/Views/DividirBoleta/,Yala/App/Logic/DividirBoleta/,Yala/App/Logic/ReceiptSplitLogic.swift,Yala/App/Services/ReceiptSplitService.swift,Yala/Utils/L10n+ReceiptSplit.swift,gateway/src/ai/schemas.ts,gateway/test/ai.receipt-split.test.ts,YalaTests/DividirBoletaPersonalizadoYVoz/,YalaUITests/DividirBoletaPersonalizadoYVoz/,tickets/backlog/2026-11-29-dividir-boleta-personalizado-y-voz.md,tickets/done/2026-11-29-dividir-boleta-personalizado-y-voz.md
esfuerzo: high
cierre: cierra-sola
release: no
pruebas-ui: si
depende: Yala/resumen-aproximados-y-estabilidad
---

## Contexto

Jürgen probó «Dividir una boleta» en Compartido en su iPhone el 29-nov-2026 (13:50 Lima, foto de una boleta de cevichería) y pidió estas mejoras en el chat ese mismo día, a las 13:58 Lima. Hay dos pantallas: la de entrada («Dividir una boleta»: foto, «¿Entre quiénes?», «¿Cómo lo dividimos?» con «Por igual / Por líneas» y «¿Quién comió qué? · opcional») y la de revisión («Revisa el reparto»: «Lo que se pidió» con «Entre todos» por línea, «Propina, servicio e impuestos» y «A cada uno»). Código: `Yala/App/Views/DividirBoleta/` (FlowView, Steps, ResultStep, Model, Texto), `ReceiptSplitLogic.swift` (incluye `ReceiptPeopleMatcher`) y `ReceiptSplitService.swift` (prompt en el cliente; el esquema `RECEIPT_SPLIT_SCHEMA` vive en `gateway/src/ai/schemas.ts`).

## Que se pide

1. **Texto bajo «¿Entre quiénes?».** «Tú siempre estás. Los demás no necesitan Yala.» suena frío. Reescríbelo amable y con la voz de marca de Yala. La idea: que pongan los nombres de todos, tengan o no Yala. No copies literal el ejemplo de Jürgen («Solo pon los nombres aunque no tengan Yala, eso no importa»). Que siga quedando claro que tú ya estás incluido, si cabe sin alargarlo.
2. **«Por líneas» pasa a «Personalizado»**, en la pantalla de entrada y en la de revisión.
3. **Cómo se pide el reparto.** «¿Quién comió qué?» limita a comida, pero se dividen cosas que no son comida.
   - Cambia el título y el placeholder por algo como «Detalla cómo lo dividimos y nosotros lo hacemos por ti», con la voz de marca y sin hablar solo de comida.
   - Debajo va una opción «O dinos cómo lo dividimos» que abre el micrófono y procesa lo dictado con IA, como en el registro de voz. Reutiliza `VoiceRecordingView` y `VoiceTranscriptionService` sin cambiarlos. Si necesitas cambiarlos, anótalo como pendiente fuera del `toca:`. Todo Compartido es gratis (decisión de Jürgen del 29-nov-2026): el dictado, la foto y el texto de esta pantalla van gratis, sin chequeo Pro. Si hoy hay algún bloqueo Pro en «Dividir una boleta», quítalo.
   - La IA usa todo junto para armar la mejor división: la foto, la voz o el texto, y los nombres de «¿Entre quiénes?». Los nombres se reconocen de forma tolerante: si el nombre es «Nero» y en el texto dice «Negro», hoy no se asocia y debe asociarse. Esto va en `ReceiptPeopleMatcher` y/o el prompt, con prueba unitaria de nombres parecidos, diminutivos y tildes, sin asociar nombres distintos de verdad.
   - Un aviso claro y visible, no escondido en letra gris chica, de que es opcional: en la próxima pantalla se detalla gasto por gasto y se puede dividir como quieras. Reemplaza el actual «Si no lo dices, eliges en la revisión…».
4. **Bug de la propina.** Jürgen escribió una propina en el texto. Yala la agregó, pero después no se podía editar y no sumaba bien al total. Toda propina, servicio o impuesto que venga de la IA (del texto, de la voz o de la boleta) queda editable y borrable como una añadida a mano, y entra bien en el total y en «A cada uno». Lleva prueba unitaria que reproduzca el caso: propina dicha en el texto, total y reparto correctos, y editarla recalcula.
5. **Revisión con más protagonismo para la división.** En cada línea de «Lo que se pidió», quién la paga («Entre todos» o los nombres) pasa a ser lo principal y el monto queda en segundo plano. Intercambia su lugar o su peso visual, lo que se lea mejor, y anota la elección en «Decidido sin consultar». Nada en índigo en estas pantallas: «Entre todos», «Añadir propina o servicio», «Otra foto» y el resto de acentos pasan al color primary. El botón principal sigue siendo el botón principal de la app.
6. **Propinas o servicios personalizados en % o en monto.** Al añadir propina o servicio, se elige porcentaje del subtotal o monto fijo, con nombre editable. Se puede añadir más de una y cada una elige cómo se reparte (como ya pasa hoy). Si el esquema de la IA necesita un campo nuevo para %, cámbialo en `schemas.ts` con su test, sin romper clientes viejos.
7. **Scroll lento en la revisión.** Mide (Instruments o el contador de repintados que ya usan otras pruebas) qué repinta de más al hacer scroll en «Revisa el reparto» y arréglalo. Lleva prueba si hay forma (por ejemplo, el cuerpo no se recalcula por fila al hacer scroll). Si el cuello está fuera del `toca:`, anótalo como pendiente con evidencia.

Pruebas unitarias en `YalaTests/DividirBoletaPersonalizadoYVoz/` (nombres tolerantes, propina de la IA editable y que suma, % contra monto) y de interfaz en `YalaUITests/DividirBoletaPersonalizadoYVoz/` (la boleta de ejemplo con «Personalizado», añadir una propina en % y editarla, el total cuadra).

Presupuesto de pruebas de interfaz:
  - Corre solo las pruebas que toca el cambio. La suite completa va una sola vez, al final.
  - Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
  - El tope total de pruebas de interfaz es 30 min. Al llegar, checkpoint o pregunta según el modo.
  - Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva). Nada de bucles de 10 min ni de comandos que se pasen del límite y queden en segundo plano a ciegas.
  - Antes de compilar en iOS, mira la carga. Si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

Dispositivos: si corres en la Max, tienes permiso para usar un segundo simulador. También puedes usar el iPhone 14 por Device MCP, que conviene para probar el micrófono y el scroll real. Respeta el candado de flota: si dice que el iPhone está ocupado, sigue con el simulador y no reintentes en bucle. En la Mini el pipeline es serial: limpiar, build con `xcodebuild -jobs 2` sin simulador booteado, bootear uno, tests y apagarlo.

Gate: arrancas sobre `origin/2.3`. Justo antes del gate, mira si el PR anterior sigue en CI. Si sigue, espera a que entre y rebasa una sola vez, con el simulador apagado. Si `2.3` no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el simulador van después de ese rebase, una sola vez. El catálogo de textos (`Yala/Resources/`) no está en el `toca:`: resuelve su cruce al ponerte al día antes del PR, con los textos nuevos en todos los idiomas que ya tiene «DividirBoleta».

DerivedData y cachés: al arrancar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen. No toques las de otra sesión viva.

Capturas: deja en `capturas/` del worktree el antes y el después de las dos pantallas, con nombres `antes-1-entrada.png`/`despues-1-entrada.png` y `antes-2-revision.png`/`despues-2-revision.png`. Suma una captura de la hoja de propina en % y otra del micrófono abierto. Lista las rutas en el resumen de cierre.

Ticket: crea `tickets/backlog/2026-11-29-dividir-boleta-personalizado-y-voz.md` al empezar y muévelo a `tickets/done/` al terminar. En el tablero, crea o mueve una card de Yala 2.3 con este título y déjala en in qa con nota y enlace al PR (`tablero … --agente frank`). Jürgen tiene que probar el dictado en su iPhone.

Cierre: commits y PR sin firma de IA (sin «Co-Authored-By» ni «Generated with»). PR contra `2.3` en auto-merge. Espera como mucho unos 5 minutos por si hay choques y cierra sin esperar el CI ni el merge. Cierra sola con `/cerrar-total`: apaga y borra los simuladores que usaste, suelta el iPhone 14 si lo tomaste y no dejes basura de build. Si el punto 3 (voz con IA) no entra completo sin cambiar archivos fuera del `toca:`, entrega lo demás y deja la voz como ticket aparte con lo que falta. No lo dejes a medias en el PR.

## Que NO hay que tocar

- Nada fuera del `toca:`. Ni `Yala/Resources/` (salvo el cruce de textos al ponerte al día) ni carpetas enteras de `Yala/`, `YalaTests/` o `tickets/`.
- `VoiceRecordingView`, `VoiceTranscriptionService` ni el registro de voz: solo se reutilizan.
- La lista de Grupos, el botón «Compartido» ni `YalaUITests/DividirBoletaSinGrupo/`, que lleva otra sesión.
- El índigo del resto de la app: el cambio a primary es solo en estas dos pantallas.

## Como se sabe que esta bien

- No queda ningún «Por líneas» ni «¿Quién comió qué?» en las dos pantallas. Los textos nuevos suenan a Yala y no hablan solo de comida.
- Dictar «Nero pagó el ceviche y la chicha entre todos» con «Nero» en la lista arma el reparto bien, y también si la transcripción dice «Negro».
- Una propina dicha en el texto aparece editable y borrable, y el total y «A cada uno» cuadran antes y después de editarla.
- Se puede añadir una propina del 10 % y un servicio de S/ 5, y los dos se reparten bien.
- El scroll de la revisión va fluido en el iPhone 14 o tiene medición de antes y después en el cierre.
- Build verde, pruebas nuevas en verde y capturas de antes y después en el cierre.

## Paso 0 — decisiones (resueltas en semiautónomo por Frank)

- **Dictado:** `VoiceRecordingView` registra movimientos personales y no sirve tal cual; se reutilizan sin cambiarlos `VoiceTranscriptionService` (tarea `receipt.transcribe`, cupo diario de recibos) y las piezas de su hoja (onda, tiempo, frase en vivo), como la voz de Grupos. Lo transcrito se suma al campo de texto (corregible) y foto + texto van en la única lectura de «Repartir». Coste: dictar + foto = 2 recibos del día; juntarlos pide `gateway/src/ai/tasks.ts` (fuera del `toca:`) → ticket aparte.
- **Pro:** no hay candado Pro en «Dividir una boleta» (solo el cupo diario del gateway). No se toca.
- **Nombres tolerantes en Swift** (`ReceiptPeopleMatcher`), sin mandar la lista de nombres a la IA: diminutivos/apodos, -ito/-ita, 1-2 letras de diferencia con misma inicial y candidata única, rechazando parejas de género (Mario/María, Luis/Luisa). Vale también para Grupos.
- **Propina del texto:** el prompt pide `people: ["@all"]` (o nombres) en un extra que la frase menciona; «Dividir una boleta» lo incluye en proporción (o «solo para»). Lo impreso sigue sin incluir (regla del 5-nov) y no rompe la prueba de `DividirBoletaSinGrupo`. Sin cambio de esquema del gateway: no hace falta desplegar el Worker.
- **%:** sin campo nuevo en el esquema; el % es de lo añadido a mano y una línea de la IA se puede pasar a % al editarla.
- **Fila de revisión:** descripción arriba; debajo quién paga en cápsula primary con peso principal; monto a la derecha en secondary.
- **Colores:** acentos índigo de las dos pantallas a primary; las iniciales mantienen su color (identidad de la persona en la imagen).
