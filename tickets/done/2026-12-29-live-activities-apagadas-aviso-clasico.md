---
id: 2026-12-29-live-activities-apagadas-aviso-clasico
status: done
priority: medium
area: "live-activities, bank-email, notifications"
created: 2026-12-29
updated: 2026-12-29
card: YAL-819
source: "Jürgen, 29-dic-2026"
---

# Aviso clásico al momento cuando el usuario apaga las Live Activities

Con las Live Activities apagadas en Ajustes de iOS, el gasto del correo del banco llegaba como notificación a los 5
minutos: el servidor abría una tarjeta que iOS no enseña. Apple Pay y el pago planificado ya avisaban en el acto.

## Qué cambió

- **La app** dice al servidor si están apagadas o encendidas: cuando iOS avisa del cambio y al volver a primer plano. Cada
  cambio se manda una vez; si no sale, se reintenta (`LiveActivities24Correo.registrarInicio`).
- **El servidor** marca ese teléfono y no le manda la tarjeta: el aviso sale en el acto. No borra la entrada porque lleva
  su silencio de noche: de noche el aviso sigue sin sonar.
- **Dos teléfonos:** la tarjeta al que las tiene encendidas y el aviso, ya, al otro. A los 5 minutos no se le repite.
- Una versión de la app que no manda el estado sigue como antes.

## Lo que hay que saber

- **Yala se entera cuando corre.** Si se apagan y Yala no vuelve a abrirse ni a despertar, el primer gasto aún llega a los
  5 minutos. Ese aviso puede despertar a Yala (`content-available`), pero iOS no lo garantiza.
- **No medido en un iPhone:** que APNs acepta el `start` con las Live Activities apagadas se leyó en el código; las pruebas
  del gateway lo reproducen con un APNs falso.
- **Sin XCUITest:** en modo prueba la app no habla con el servidor, y el resultado es una notificación del sistema.
- Hace falta desplegar `gateway/` antes de que la app con este cambio llegue a la gente: un gateway anterior toma
  `activas: false` como un registro normal, y la app no lo repite hasta 7 días después.

## Probar en el iPhone 14 (cuando el gateway esté desplegado)

1. Con el correo del banco conectado, Ajustes de iOS › Apps › Yala Dev › Live Activities: apagar.
2. Abrir Yala Dev unos segundos y cerrarla.
3. Reenviar un aviso del banco: la notificación llega en el acto y se aprueba al mantenerla pulsada.
4. Encender Live Activities, abrir Yala Dev, reenviar otro: sale la tarjeta.

Pruebas: `gateway/test/liveactivityApagadas/` y `YalaTests/LiveActivities24/Apagadas/`.
