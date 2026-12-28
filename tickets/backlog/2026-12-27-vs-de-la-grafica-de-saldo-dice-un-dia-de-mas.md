---
id: 2026-12-27-vs-de-la-grafica-de-saldo-dice-un-dia-de-mas
status: backlog
priority: low
area: "panel, trends"
created: 2026-12-27
updated: 2026-12-27
source: "capturas de YAL-788"
---

# El «vs» de la gráfica de saldo del Panel dice un día de más

El 25 dic, con «Este mes», la gráfica de saldo dice «vs 26 nov»; el día equivalente es el 25 nov. Con «Mi mes» pasa igual: el
27 dic dice «vs 28 nov». El porcentaje usa el saldo de ese día de más.

**Lo medido:** las dos capturas. **Lo que supongo, sin comprobar:** `DateAlignmentHelper.clippedPreviousPoints` deja un día de
margen para el eje de la gráfica, y la cifra toma el último punto visible.

Estadísticas ya corta en el día equivalente a hoy (`untilToday`, decisión 29 de la revisión 2.3); el Panel conserva la regla
anterior.
