---
id: paywall-ios-rediseno-visual-mascota
status: done
priority: high
area: "free-trial-ui-paywall, pro"
created: 2026-12-20
updated: 2026-12-20
card: YAL-637
source: "revisión del paywall YAL-609 + ejemplo de Threads de @karim_mp4, aprobado por Jürgen el 20-dic-2026"
---

# Paywall iOS: «Hoy pagas S/ 0.00», animaciones con la mascota y línea de tiempo

La página de Pro (Ajustes › Yala Pro) y la oferta de prueba explicaban Pro con mucho texto, el botón cambiaba de nombre
según el plan y «Así funciona la prueba» ponía el último día para cancelar **después** del cobro.

## Qué cambia para quien la ve

1. **Vitrina con Yala IA arriba.** En vez de la rejilla «Qué incluye Pro», cuatro demostraciones cortas que rotan solas
   (~4 s cada una), con la Gota haciendo el gesto de cada función:
   - «Dilo y queda apuntado»: ondas de voz → aparece la fila «Almuerzo».
   - «Una foto al recibo y listo»: un recibo escaneado → «Supermercado».
   - «Pregúntale a Yala IA»: «¿Cuánto gasté en comida?» → «S/ 420.00 este mes».
   - «Cuentas y presupuestos sin límite»: Ahorros, Tarjeta, Viajes y el ∞.
   Los puntos de abajo cambian de demostración. Con «Reducir movimiento» se queda quieta en el resultado; con la mascota
   apagada sale el icono de la función. Una sola Gota animada por pantalla: con la mascota encendida, la estrella de la
   cabecera desaparece. Para VoiceOver es una sola frase con las cuatro funciones.
2. **El anual dice lo que cuesta al mes**: «Sale a S/ 8.32 al mes · ahorras 35 %», debajo del importe anual (App Store
   3.1.2), con los precios reales de la tienda. La insignia «Ahorra N %» se queda.
3. **«Hoy pagas S/ 0.00»** junto al botón, con el primer cobro («Primer cobro · 20 de enero — S/ 99.90 al año») y el
   aviso de 2 días antes si de verdad se puede agendar; si no, «Cancela hasta un día antes y no pagas nada». Con Yala IA,
   el aviso lo dice ella. El cero sale en la moneda y el formato de la tienda. Sin prueba: el precio de hoy y «Se renueva
   cada año/mes. Cancela cuando quieras.».
4. **Un solo botón**: «Empezar mi mes gratis» (prueba de N días: «Empezar mis N días gratis»; sin prueba, «Suscribirse»
   o «Volver a Pro», como antes).
5. **«Así funciona la prueba» en orden de calendario**, debajo del botón: Hoy → el aviso (si se agenda) → «Hasta el 19
   de enero» (cancelar sin pagar) → el cobro.

No cambian precios, planes ni StoreKit, ni la hoja del final de Primeros pasos, ni «Pruébalo ahora».

## Referencias de Mobbin

Capturas estáticas, usadas como referencia de composición:

- Buddy — mascota grande arriba y titular corto: https://mobbin.com/screens/1a92a7c4-bc11-4621-9e59-2ec87b123f70
- Yazio — mascota junto a la promesa: https://mobbin.com/screens/d444f04c-d1b9-4872-a056-a0dff266f600
- AllTrails — «Billed today $0.00» junto al botón: https://mobbin.com/screens/a07ff209-a9e2-4f29-96f3-0b41febcd304
- komoot — hoy / después de la prueba en dos filas: https://mobbin.com/screens/733c8b5b-05de-4fab-a89c-70d52ca487bb
- Blinkist — línea de tiempo de la prueba con hilo: https://mobbin.com/screens/1c74c6aa-ae67-4bdf-811f-9019e3ad8564
- Headspace — pasos de la prueba en orden: https://mobbin.com/screens/4a6dfdc3-367e-4d16-a296-489f576e9e79

## Qué se tocó

- `Yala/App/Views/Subscription/PaywallRedisenoVisual/`: textos (tabla propia `PaywallRedisenoVisual`, 16 idiomas,
  voseo en es-AR), lógica pura (botón, línea de tiempo, línea del anual, importe en la moneda de la tienda, vitrina) y
  vistas (`PaywallVitrinaPro`, `PaywallPlanesPicker`, `PaywallHoyPagasCard`).
- `ProPurchaseComponents.swift`: `ProPaywallBody` (orden nuevo y botón único), `ProTrialTimeline` (orden de calendario)
  y `ProPaywallHeader` (estrella solo con la mascota apagada; la línea del aviso se mudó a «Hoy pagas»). `ProPlanCard`,
  `ProLegalFooter` y `ProIncludedGrid` sin cambios de firma ni de aspecto (la rejilla sigue en Pro activo y en la
  bienvenida a Pro).
- Pruebas: `YalaTests/PaywallRedisenoVisualMascota/` (nueva). Ajustadas fuera del `toca`: el nombre del botón en
  `YalaProLote06UITests` y el sitio de la línea del aviso en `MascotaPresupuestosTests`.

## Capturas

En `capturas/` del PR y en `~/Claude/entregas/2026-12-20-paywall-ios-rediseno-visual-mascota/evidencia/`.

## Device-QA pendiente (iPhone de Jürgen)

1. Ajustes › Yala Pro: la vitrina rota sola y los puntos cambian de demostración.
2. Ajustes › Accesibilidad › Movimiento › Reducir movimiento: la vitrina queda quieta.
3. Precio real en soles: «Hoy pagas S/ 0.00» y «Sale a S/ X al mes · ahorras N %».
