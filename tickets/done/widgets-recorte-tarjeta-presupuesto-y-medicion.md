---
id: widgets-recorte-tarjeta-presupuesto-y-medicion
status: done
priority: medium
area: "live-activities, budgets, telemetry"
created: 2026-12-22
updated: 2026-12-22
card: YAL-689
source: "auditoría de widgets de iOS (YAL-680), decisiones 3A y 5A de Jürgen"
---

# Sale la tarjeta en vivo de presupuesto y se mide qué widgets hay puestos

Al pasarte de un presupuesto salía una tarjeta en vivo y, a los minutos, una notificación que decía lo mismo. Y no se sabía
qué widgets tiene puestos la gente, que hace falta para retirar del todo los ocultos.

## Resolución

- Cruzar un umbral manda solo la notificación de siempre, en el momento, una por umbral y con los ajustes de siempre.
- La tarjeta que una versión anterior dejó abierta se cierra al volver a Yala, haya vencido o no. Su aviso programado se
  conserva, porque es el único de ese umbral. Por eso siguen el tipo de la tarjeta y su dibujo en la extensión; se fueron la
  lógica que la abría y sus textos en los 16 idiomas.
- Como mucho una vez al día (día UTC) por aparato sale `widgetPuesto.<tipo>.<tamaño>` por cada widget distinto puesto. El
  tipo es el `kind` del widget, así que los nuevos, los ocultos y los de la pantalla bloqueada entran solos.
- `widgetPuesto.ninguno` es «se midió y no tiene». Si iOS no contesta no sale nada y se reintenta en la siguiente vuelta.

## Queda aparte

El despliegue del panel. Los widgets puestos no salen en «Lo que más se usa» y todavía no tienen su propio bloque.
