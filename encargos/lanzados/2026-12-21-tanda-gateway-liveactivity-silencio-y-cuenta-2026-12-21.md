Yala
# Gateway 2.4: silencio nocturno en el aviso único de gasto y campos de cuenta regresiva y tarjeta unida
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-666
toca: gateway/src/mail/liveactivityCorreo/tarjeta.ts, gateway/src/mail/liveactivityCorreo/contrato.ts, gateway/src/mail/liveactivity.ts, gateway/test/liveactivity-silencio-nocturno/silencio.test.ts, gateway/test/liveactivity-notificacion-unica/notificacion-unica.test.ts, gateway/test/liveactivity-correo.test.ts, gateway/test/liveactivity-correo-completa-applepay/completa.test.ts
release: no

## Contexto
Lote nocturno de 2.4 en el servidor (gateway), completamente disjunto de la app iOS y de la webapp. Agrupa dos cards cerradas y sin decisiones pendientes:

1. **YAL-666 — De noche, el aviso único de Apple Pay y correo suena: que respete el silencio.**
   Con el PR #1628 («una sola notificación por gasto»), el servidor manda el aviso único con sonido a cualquier hora. El silencio nocturno (#1635) solo cubre la tarjeta del correo.
2. **YAL-660 — Servidor: mandar la hora de fin de la tarjeta del correo y la marca de tarjeta unida.**
   La app iOS ya pinta «Se va en m:ss» y la tarjeta unida (YAL-650), pero el gateway aún no envía seVaEn ni unida: true.

Rama base: 2.4. No esperar CI ni merge de ningún otro PR.

## Qué hay que hacer
1. **YAL-666 (silencio nocturno en aviso único):**
   - En cerrarTarjetasCorreoVencidas (gateway/src/mail/liveactivityCorreo/tarjeta.ts), cuando el aviso es único y los teléfonos de la persona están en su horario de silencio (enSilencio), enviar el aviso con callado: true junto a unico. BankMailNoticeOptions ya admite ambos.
   - Agregar/actualizar prueba en gateway/test/liveactivity-silencio-nocturno/silencio.test.ts y/o gateway/test/liveactivity-notificacion-unica/notificacion-unica.test.ts: un pago de Apple Pay confirmado por correo a las 2:00 en el huso del teléfono manda un solo aviso, pasivo y sin sonido; a las 12:00 suena.
2. **YAL-660 (campos de tarjeta del correo y tarjeta unida):**
   - En el push de inicio de la tarjeta del correo (gateway/src/mail/liveactivityCorreo/contrato.ts y tarjeta.ts, contrato TarjetaBancoCorreoAtributos), mandar seVaEn = fin de sus 5 minutos en segundos desde 1970 (el mismo instante que su stale-date).
   - En estadoApplePayCompletado (gateway/src/mail/liveactivity.ts), añadir unida: true. Los textos los pone la extensión: el servidor no traduce nada.
   - Cubrir ambos campos con pruebas en gateway/test/liveactivity-correo.test.ts y gateway/test/liveactivity-correo-completa-applepay/completa.test.ts.

## Qué NO hay que tocar
- No desplegar el gateway (los despliegues a staging/producción los hace Dan).
- No tocar la app iOS (Yala/), la extensión ni webapp/.

## Cómo se sabe que está bien
- Toda la suite del gateway en verde (npm test y typecheck en gateway/), con casos nuevos que fallen si se revierte cada cambio.
- Commits y PR sin firma de IA.
- Abrir PR hacia 2.4 y dejarlo en auto-merge apenas queda abierto con el CI en marcha (sin esperar a que termine el CI ni el merge).
- Terminar con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Se toca `gateway/src/mail/notify.ts`, fuera del `toca:`?** → Sí, dos líneas.
Por qué: el cuerpo de la notificación única ponía el sonido siempre e ignoraba `callado`; sin eso el cambio pedido no tiene efecto. Ninguna otra sesión lo toca. Alternativa descartada: rehacer el cuerpo desde `tarjeta.ts`, que duplica el contrato.

**D2 · Con varios teléfonos, ¿cuándo calla?** → Solo si todos están en silencio; sin horario cuenta como despierto.
Por qué: el aviso va igual a todos y no se sabe qué token de aviso es de qué teléfono. Alternativa descartada: callar si uno duerme, que dejaría sin sonido al despierto.

**D3 · ¿Qué hora cuenta?** → La de salida del aviso, no la del pago.
Por qué: es cuando sonaría.

**D4 · ¿Dónde va `seVaEn`?** → En los atributos (`TarjetaBancoCorreoAtributos`), no en el estado.
Por qué: ahí lo declara la app.
