# Calendario de Pagos planificados: propuestas

Pedido de Jürgen del 29-nov-2026 sobre su iPhone (Planificación › Pagos planificados › vista calendario, «Próximo
mes»): el calendario se ve chico, los logos no se distinguen y el número que va debajo de los logos (el monto del día)
se confunde con el número del día. Encargo solo de diseño: aquí no se toca la app.

- **Artifact (público):** https://claude.ai/artifact/7v8huHDJTuAAqwia9ZYouw
- **Maqueta interactiva:** `index.html` (abrir en un navegador; botón «Texto grande» arriba, y cada día se puede tocar).
  Es la misma página que el artifact de la entrega.
- **Capturas del estado actual:** `capturas/` (simulador iPhone 17 Pro, iOS 27.2, semilla de desarrollo, modo oscuro).
- **Capturas de las maquetas:** `maquetas/` (render de `index.html` a 390 pt, texto normal y grande).
- **Capturas de referencias:** `referencias/`.

## Cómo está hoy

Código en `origin/2.3`: `ScheduledPaymentsListView.calendarGrid` / `calendarDayCell`,
`PaymentLogoCalendarMark` y `PaymentIconCalendarMark` (`SubscriptionBrandBadge.swift`) y
`ScheduledPaymentCalendarLegend`.

1. **Dos números por celda.** Día arriba (`caption2`) y monto compacto abajo (9 pt fijos): «2 · 27», «28 · 6,389».
2. **Logos de 12 pt dentro de un aro de 15 pt**, con el aro del color del estado como única señal de pagado, vencido o
   pendiente.
3. **Como mucho 2 logos y un «+N» de 8 pt fijos** (`calendarMarkLimit = 2`), que no crece con el texto grande.
4. **Celdas de ~44 pt de ancho y 50 de alto mínimo**: el calendario va dentro de una tarjeta con su propio margen.

La captura de Jürgen no se guarda aquí: trae sus pagos reales.

## Referencias

| App | Link | Captura | Cómo es su calendario | Qué se toma |
|---|---|---|---|---|
| SubsDay: Subscription Calendar | [enlace](https://apps.apple.com/us/app/id6743316600) | ![SubsDay: Subscription Calendar](referencias/subsday-1.jpg) | iPhone. Calendario mensual oscuro donde el logo del servicio llena la celda y el número del día queda chico en una esquina. El total del mes va grande arriba. | El logo como protagonista de la celda y el día pequeño en la esquina (A y C). |
| SubCal – Subscription Tracker | [enlace](https://apps.apple.com/us/app/id6758028657) | ![SubCal – Subscription Tracker](referencias/subcal-1.jpg) ![SubCal – Subscription Tracker](referencias/subcal-2.jpg) | iPhone. Mes con un logo chico por día y un punto de color por ciclo. Al tocar un día, la lista de ese día sale debajo con «4 renovaciones · US$117.87». El día elegido lleva borde de color; el gasto del mes va arriba. | Tocar un día filtra la lista de abajo, con el total del día en su cabecera (A). |
| Chronicle – Bill Organizer | [enlace](https://apps.apple.com/us/app/id572561420) | ![Chronicle – Bill Organizer](referencias/chronicle-1.jpg) ![Chronicle – Bill Organizer](referencias/chronicle-2.jpg) | iPhone y Mac. Mes compacto con puntos de color por día y, debajo, las facturas agrupadas en «Vence pronto» y «Vence después», cada grupo con su total («3 facturas · $228.57»). | El estado también como sección con nombre, no solo como color, y el total por grupo. |
| Rocket Money | [enlace](https://apps.apple.com/us/app/id1130616675) | ![Rocket Money](referencias/rocket-money-1.jpg) | iPhone. La pestaña Recurrentes abre con una tarjeta «Próximos» que dice en una frase cuántos cargos vienen en 7 días y por cuánto, con la semana en una tira y la lista debajo. | El resumen del período en una frase o cápsula sobre el calendario (A y B). |
| Subscription Manager: Subby | [enlace](https://apps.apple.com/us/app/id6739703718) | ![Subscription Manager: Subby](referencias/subby-1.jpg) ![Subscription Manager: Subby](referencias/subby-2.jpg) | iPhone. No tiene calendario mensual: abre con un racimo de logos grandes y «6 por pagar · $142 este mes», y una fila de «lo próximo» con logos grandes. | Logos grandes y redondos y el conteo del mes junto al monto (resumen de A). |
| Calendario de iOS (vista mes) | [enlace](https://support.apple.com/guide/iphone/change-how-you-view-events-iphfd1054569/ios) | — | Patrón del sistema. La vista mes del iPhone tiene tres densidades: Compacta (una marca que resume el día), Apilada (una barra por evento) y Detalles (el título de cada evento). Hoy va en un círculo de color sobre el número, y la lista del día se puede ver debajo del mes. | La idea de densidades: B es la «compacta», A la «apilada»; y hoy como número en círculo de acento. |

Descartadas: **Bobby** (existe, iPhone, pero sin vista calendario: lista de suscripciones), **Tilla** (Android) y **TrackMySubs** (web, no app de iPhone). Verificadas el 29-nov-2026 en la App Store de EE. UU.

## Propuestas

Las tres comparten tres cambios: la celda **sin monto**, el calendario **a todo el ancho** (sin la tarjeta alrededor)
y el **estado con forma además de color** (✓ pagado, ! vencido, sin marca pendiente; logo atenuado si está pagado).

### A · Celda alta con mosaico (recomendada)

- Un pago: logo de 26 pt. De 2 a 4: mosaico 2×2 con logos de 20 pt. Con 5 o más: tres logos y «+N» en el cuarto hueco.
- Día arriba a la izquierda; hoy, en cápsula índigo. Marca de estado del día arriba a la derecha (prioridad: vencido,
  luego todo pagado).
- Al tocar un día: la lista de ese día con nombre, estado y monto, debajo del calendario (la que ya existe hoy y ya se
  filtra al tocar), con el total del día en su cabecera.
- Total del mes: tres cápsulas sobre el calendario (pagado, por pagar, vencido).
- Texto grande: la celda crece en alto (~86 pt) y el día crece; el mosaico mantiene su tamaño.

### B · Pila y semana que se abre (alternativa)

- Un logo de 28 pt por día, el del pago más urgente; con más pagos, una pila de hasta dos discos detrás, sin número.
- Al tocar un día: un cajón a todo el ancho bajo esa semana con la lista del día y su total.
- Total del mes: una línea bajo el título del mes («Por pagar S/ … · N pagos»).

### C · Mosaico de color (exploratoria)

- La celda se pinta con el color del pago; con 2, se parte en dos; con 3 o más, la segunda mitad dice «+N».
- Pagado: color apagado y ✓. Vencido: borde rosa y !.
- Al tocar un día: hoja desde abajo con la lista y el total del día.
- Total del mes: barra bajo el calendario.
- Riesgo: muchos logos reales son foto o dibujo; habría que sacarles un color, y los colores de marca juntos chocan
  con la paleta de Yala.

## Recomendación

**A.** Es la única que enseña varios pagos por día sin abrir nada, que es lo que pide «qué debo y cuándo». Saca el
monto de la celda y lo lleva a la lista del día, que ya existe. Marca el estado con icono además del color. Y es la que
menos cambia la pantalla: celda más alta, marca de logo nueva y resumen del mes.

## Preguntas para Jürgen

1. ¿Cuál implementamos: A, B o C?
2. ¿El resumen del mes en tres cápsulas (pagado, por pagar, vencido), o un solo total «Por pagar»?
3. ¿Los ingresos planificados (el sueldo) van en el calendario igual que los pagos, o solo en la lista?
4. ¿Quitamos la tarjeta alrededor del calendario para ganar ancho?

## Fuera de este encargo

- La implementación va en otro encargo, cuando Jürgen elija.
- `tickets/backlog/scheduled-payment-start-date-is-ignored-by-the-calendar.md` sigue abierto y no se toca aquí.
