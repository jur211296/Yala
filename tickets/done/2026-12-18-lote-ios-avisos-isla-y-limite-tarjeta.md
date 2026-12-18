---
id: 2026-12-18-lote-ios-avisos-isla-y-limite-tarjeta
status: done
priority: medium
area: "notifications, live-activities, accounts"
created: 2026-12-18
updated: 2026-12-18
card: YAL-599
source: "hallazgos de la noche del 17 al 18-dic en 2.4 (decisión t2469u de Jürgen); cards YAL-599, YAL-600 y YAL-595"
---

# Avisos que llegan de la nube, monto de la isla del correo según la región y prueba estable del límite de tarjeta

## 1. Avisos que cambian desde la nube (YAL-599)

**Antes:** cambiar la hora de un recordatorio o un reporte, o apagarlo, desde la web o desde otro iPhone llegaba por la nube,
pero el iPhone seguía avisando a la hora vieja (o avisando estando apagado) hasta abrir Ajustes › Notificaciones. El
arranque solo reprogramaba si faltaban avisos pendientes.

**Ahora:** tras cada sincronización que trae cambios (Modo Nube: `.cloudSyncAppliedRemoteChanges`; espejo de iCloud: el
borde final de `NSPersistentStoreRemoteChange`), `AppBootstrapper.reprogramarAvisosTrasCambioRemoto` compara una huella de
cada aviso (encendido, hora, minuto, tipo, días, configuración, nombre y texto) con la de la última pasada
(`AvisosDesdeNube.plan`) y reprograma solo los que cambiaron, uno a uno con `scheduleNotification`; los que llegaron
apagados se cancelan y los borrados en otro dispositivo retiran sus pendientes. Sin huella previa (primera pasada del
proceso) los reprograma todos: idempotente y barato (pocos avisos). Respeta `PersonalRemindersPause`, el interruptor
general y el borrado de cuenta armado, porque todo pasa por `scheduleNotification`.

**Por qué no `rescheduleAllNotifications` (contradicción con el encargo, que lo nombraba):** ese método retira además los
pendientes de pagos programados, presupuestos y grupos, que esta pasada no vuelve a poner; el encargo prohíbe tocar los
avisos de grupos y de pagos programados.

Pruebas: `YalaTests/AvisosDesdeNube/AvisosDesdeNubeTests` (plan, huella del modelo y cableado en los dos caminos).

## 2. Monto de la isla del correo según la región (YAL-600)

La app manda `localeNumeros` (`Locale.current.identifier`) en la plantilla de inicio, y entra en la firma del registro:
cambiar la región vuelve a registrar en la siguiente vuelta a primer plano. El gateway lo normaliza a BCP 47
(`localeDeNumeros`: `de_DE` → `de-DE`, `en_US@rg=dezzzz` → `en-DE`; ilegible o no soportado → nada) y formatea con él la
cifra grande y el monto corto; sin región, en-US como antes. Sin moneda, la isla enseña la cifra entera, como Apple Pay.

**Medido:** es_ES con 1 254,90 da «1255», no «1.255» como decía el encargo: CLDR no agrupa en español los números de
cuatro cifras (dos cifras mínimas), y así lo hacen igual Apple e ICU. La paridad se fijó con lo medido.

Pruebas: `YalaTests/LiveActivityCorreoBanco/MontoRegion/MontoRegionTests` y `gateway/test/liveactivity-correo.test.ts`
(«el monto según la región del iPhone»), con los mismos casos. **El despliegue del gateway lo hace Dan.**

## 3. Prueba estable del límite de la tarjeta (YAL-595)

`LimiteTarjetaUITests` lleva el campo a la franja central con arrastres cortos (`bringToCentralBand`) y espera el foco y
el teclado antes de borrar y escribir (`focusAtEnd`, que repite el toque una vez si no tomó). El fallo venía de la
prueba, no de la app: el bucle paraba en cuanto el campo asomaba pegado al borde de abajo.

## Device-QA (no bloquea)

1. En el iPhone 14 con Yala Dev y la cuenta de pruebas, crea un recordatorio `PRUEBA-hora` a una hora cercana.
2. Desde Yala web (staging), cámbiale la hora a 2 min de ahora.
3. Vuelve al iPhone sin abrir Ajustes › Notificaciones: tiene que sonar a la hora nueva. Apágalo en la web: no debe sonar.
4. Con la región del iPhone en Alemania y el correo del banco conectado, manda un correo de prueba de 1.254,90 EUR: la
   isla dice «1.255» y la tarjeta «€ 1.254,90» (tras el despliegue del gateway).
5. Borra `PRUEBA-hora` al terminar.
