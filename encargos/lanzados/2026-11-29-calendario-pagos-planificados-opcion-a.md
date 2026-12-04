Yala
# Calendario de Pagos planificados más grande, opción A (celda alta con mosaico, sin monto en la celda) y sin fechas anteriores a la fecha de inicio
---
toca: Yala/App/Views/Planning/ScheduledPaymentsListView.swift,Yala/App/Views/Planning/SubscriptionBrandBadge.swift,Yala/App/Views/Planning/Components/ScheduledPaymentStatusViews.swift,Yala/Utils/ScheduledPaymentDateCalculator.swift,YalaTests/CalendarioPagosOpcionA/,YalaUITests/CalendarioPagosOpcionA/,tickets/backlog/2026-11-29-calendario-pagos-planificados-opcion-a.md,tickets/done/2026-11-29-calendario-pagos-planificados-opcion-a.md,tickets/backlog/scheduled-payment-start-date-is-ignored-by-the-calendar.md,tickets/done/scheduled-payment-start-date-is-ignored-by-the-calendar.md
esfuerzo: medium
cierre: cierra-sola
release: no
pruebas-ui: si
depende: Yala/cambio-de-periodo-sin-datos-viejos
---

## Contexto

El 29-nov-2026 Jürgen pidió, con una captura de su iPhone (Planificación › Pagos planificados › vista calendario), un calendario más grande: los logos no se distinguen y el monto que va debajo de los logos se confunde con el número del día. Una sesión de diseño (PR #1230, ya mergeado en `2.3`) dejó tres propuestas. Jürgen eligió la **opción A** (decisión t2069u, 29-nov-2026).

Diseño de referencia (fuente de verdad, léelo antes de empezar):
- `docs/diseno/calendario-pagos-planificados/README.md`: sección «Propuestas», apartado «A · Celda alta con mosaico (recomendada)», y los tres cambios comunes del párrafo anterior.
- `docs/diseno/calendario-pagos-planificados/maquetas/propuesta-a-normal.png` y `propuesta-a-texto-grande.png`.
- `docs/diseno/calendario-pagos-planificados/index.html` (maqueta interactiva; artifact público https://claude.ai/artifact/7v8huHDJTuAAqwia9ZYouw).
- Estado actual: `docs/diseno/calendario-pagos-planificados/capturas/`.

Código actual (en `origin/2.3`): `ScheduledPaymentsListView.calendarGrid` y `calendarDayCell` (con `calendarMarkLimit = 2`), `PaymentLogoCalendarMark` y `PaymentIconCalendarMark` en `SubscriptionBrandBadge.swift`, y `ScheduledPaymentCalendarLegend` en `Components/ScheduledPaymentStatusViews.swift`.

## Que se pide

Implementar la opción A tal como está en el README y en las maquetas:
1. **Celda sin monto.** Solo el número del día y los logos.
2. **Calendario a todo el ancho**, sin la tarjeta que lo rodea hoy.
3. **Estado con forma además de color**: ✓ pagado, ! vencido, sin marca si está pendiente; logo atenuado si está pagado. La marca de estado del día va arriba a la derecha, con prioridad: primero vencido, luego todo pagado.
4. **Mosaico de logos**: con un pago, logo de 26 pt; de 2 a 4 pagos, mosaico 2×2 con logos de 20 pt; con 5 o más, tres logos y «+N» en el cuarto hueco. Los pagos sin logo usan la marca de ícono de subcategoría que ya existe (`PaymentIconCalendarMark`) al mismo tamaño.
5. **Día arriba a la izquierda**; hoy, en cápsula índigo (el acento de la app).
6. **Al tocar un día**, la lista de ese día que ya existe debajo del calendario (y que ya se filtra) muestra en su cabecera el total del día. Cada fila mantiene nombre, estado y monto.
7. **Total del mes en tres cápsulas** sobre el calendario: pagado, por pagar y vencido. La de vencido solo aparece si hay algo vencido.
8. **Texto grande**: la celda crece en alto (unos 86 pt) y el número del día crece; el mosaico mantiene su tamaño.
9. La leyenda (`ScheduledPaymentCalendarLegend`) se ajusta a las marcas nuevas, o se quita si las cápsulas y las marcas ya lo explican. Elige tú según la maqueta.

Las preguntas 2 a 4 del README no tienen respuesta explícita de Jürgen. Al elegir la A, se toma lo que dice la propuesta: tres cápsulas y sin tarjeta alrededor. Los ingresos planificados (como el sueldo) se quedan en el calendario igual que hoy, sin cambio de criterio. Anótalo en el cierre.

Textos: reutiliza las claves de L10n que ya existen («Pagado», «Por pagar», «Vencido», total, etc.). No toques `Yala/Resources/`. Si hace falta una clave nueva sí o sí, déjala anotada en el ticket como pendiente de traducción y dilo en el cierre.

Tests unitarios en `YalaTests/CalendarioPagosOpcionA/`: reparto del mosaico (1, 2–4 y 5 o más con «+N»), prioridad de la marca de estado del día, totales de las tres cápsulas y total del día. Si hace falta una prueba de interfaz, va en `YalaUITests/CalendarioPagosOpcionA/`.

Presupuesto de pruebas de interfaz:
  - Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
  - Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
  - Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
  - Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva); nada de bucles de 10 min ni comandos que se pasen del límite y queden en segundo plano a ciegas.
  - Antes de compilar en iOS mira la carga: si otra sesión compila con xcodebuild en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.

Dispositivos: tienes permiso para usar un segundo simulador o el iPhone 14 por Device MCP (candado de flota: si dice que está ocupado, sigue con el simulador y no reintentes en bucle). Pipeline serial en la Mini: limpiar → build con `xcodebuild -jobs 2` sin simulador booteado → bootear uno → tests → apagarlo.

Gate: arrancas sobre `origin/2.3`. Justo antes del gate, mira si el PR anterior sigue en CI. Si sigue, espera a que entre y rebasa una sola vez, con el simulador apagado. Si `2.3` no se movió, sigue de frente. Si ese CI falla, no esperes: rebasa con lo que haya y sigue. El build y el simulador van después de ese rebase, una sola vez.

DerivedData y cachés: al arrancar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen. No toques las de otra sesión viva.

Capturas: deja `capturas/antes.png` y `capturas/despues.png` en el worktree (vista calendario de Pagos planificados, modo oscuro, con días de 1, 3 y 5 o más pagos y uno vencido). Agrega también `capturas/despues-texto-grande.png`. Lista las rutas en el resumen de cierre.

Ticket: crea `tickets/backlog/2026-11-29-calendario-pagos-planificados-opcion-a.md` al empezar y muévelo a `tickets/done/` al terminar. En el tablero, mueve la card «Elegir propuesta del calendario de Pagos planificados» (`tablero-elegir-propuesta-del-calendario-de-pagos-rabi`) a done con una nota que enlace el PR (`tablero mover … --a done --agente frank`).

Cierre: commits y PR sin firma de IA (sin «Co-Authored-By», sin «Generated with»). PR contra `2.3` en auto-merge. Espera como mucho unos 5 minutos por si hay choques, y cierra sin esperar el CI ni el merge. Cierra sola con `/cerrar-total`: apaga y borra los simuladores que usaste, suelta el iPhone 14 si lo tomaste y no dejes basura de build.

## Arreglo sumado: fechas anteriores a la fecha de inicio (Jürgen 29-nov-2026, 09:53, t2073u)

Hoy, un pago planificado con fecha de inicio futura enseña ocurrencias en fechas anteriores a ese inicio, en el calendario, la lista y los totales. No deben aparecer antes del inicio.

- Ticket: `tickets/backlog/scheduled-payment-start-date-is-ignored-by-the-calendar.md`. Al terminar, muévelo a `tickets/done/`.
- Card del tablero: «Un pago planificado con fecha de inicio futura enseña fechas anteriores a ese inicio» (`tablero-un-pago-planificado-con-fecha-de-inicio-bh2c`). Al cerrar, muévela a done con el link del PR (`--agente frank`).
- Causa conocida: `ScheduledPaymentDateCalculator.applyPostFilters` (`Yala/Utils/ScheduledPaymentDateCalculator.swift`) usa solo `createdAt` como límite inferior. La fecha de inicio no se guarda aparte: hoy es el primer `nextDueDate`.
- Arreglo: que ninguna ocurrencia salga antes del inicio, ni en el calendario ni en la lista ni en los totales. Cuida no esconder las ocurrencias vencidas e impagas que ya empezaron.
- La nota de la card recoge una decisión de Jürgen del 26-oct-2026: un campo nuevo en CloudKit para la fecha de inicio. Ese cambio tocaría el modelo, la sincronización y la migración, que no están en el `toca:`. Arregla lo que se pueda hacer bien dentro de la calculadora. Si el arreglo correcto exige el campo nuevo, no salgas del `toca:`: déjalo explicado en «Necesita de ti» y deja la card abierta en vez de moverla a done.
- Test en `YalaTests/CalendarioPagosOpcionA/`: un pago mensual creado hoy con inicio dentro de dos meses no tiene ocurrencias antes del inicio, y sí la del inicio en adelante. Agrega también un caso de pago de una vez con fecha futura.
- En las capturas de cierre, si se puede, incluye el mes anterior al inicio de un pago así, sin marcas.

## Que NO hay que tocar

- Nada fuera del `toca:`. Ni `Yala/Resources/` ni carpetas enteras de `Yala/`, `YalaTests/` o `tickets/`.
- La lista y la línea de tiempo de Pagos planificados, la cabecera (`heroSection`, que ajusta otra sesión) y el widget.
- Las propuestas B y C.

## Como se sabe que esta bien

- La celda ya no muestra montos. Los logos se ven a 26 pt (uno solo) o a 20 pt (mosaico), y con 5 o más pagos aparece «+N».
- El calendario va a todo el ancho y el estado se distingue sin depender del color.
- Al tocar un día, la lista muestra ese día con su total en la cabecera. Las tres cápsulas del mes suman bien.
- Con texto grande, la celda crece y nada se corta.
- Ningún pago muestra fechas anteriores a su fecha de inicio en el calendario, la lista ni los totales, con test.
- Los tests nuevos pasan, el build está verde y las capturas de antes y después están en el cierre.

## Paso 0 — decisiones (resueltas en semi, sin consultar: todas menores y reversibles)

1. **Fecha de inicio sin campo nuevo.** La próxima fecha (`nextDueDate`) solo se mueve al pagar (`lastPaidDate`), al
   saltar (`skippedDates`), al reanudar o al hallar un movimiento enlazado; el borrador de la Bandeja no la mueve hasta
   aprobarse. ⇒ mientras no haya pagos ni saltos, `nextDueDate` ES el inicio y se usa como límite inferior
   (`ScheduledPayment.knownStartDate` → `PaymentParams.startDate`), **solo para fechas futuras**: una fecha pasada
   anterior a la próxima puede ser un pago hecho con movimiento enlazado (`hasLinkedTransaction` avanza sin
   `lastPaidDate`; medido con la semilla). Las vencidas sin pagar siguen saliendo. Residual (fechas pasadas antes del
   inicio) pide el campo nuevo: card y ticket siguen abiertos.
2. **El límite va en el puente `dateCalculatorParams`**, así lo heredan lista, calendario, totales, Panel, flujo,
   avisos y widget (todos leen de ahí). Los parámetros que arma el editor no cambian.
3. **Leyenda: se queda**, con las marcas nuevas (✓ / ! / ○). La usa un XCUITest y ayuda con el color.
4. **Total del día por divisa, sin «N pagos»**: no hay clave de texto para ese contador. Nada nuevo en `Yala/Resources/`.
5. **Cápsulas**: misma regla que la cabecera (sin ingresos ni saltados; lo pendiente solo si el pago está activo) y
   misma conversión de divisa. «Por pagar» = pendiente no vencido.
6. **Dos aserciones fuera del `toca:`** (`YalaTests/PagosPlanificadosChipsVista/PagosChipsVistaTests.swift`) fijaban
   «dos marcas por celda» y el aro de color: la opción A las deja obsoletas y se actualizan al contrato nuevo.
7. **Paridad con el conector y la web**: `shared-core/src/logic/schedule.ts` replica la regla (fuera del `toca:`,
   diez líneas); sin ella el golden de paridad `MCPAppParityGoldenTests` divergía.
8. **Capturas**: mismos datos para antes y después (semilla de desarrollo + pagos añadidos en el store del simulador),
   antes con un build de `origin/2.3` sin tocar.
