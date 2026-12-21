Yala
# Tarjetas de gasto: cuenta regresiva «Se va en…» y texto de la tarjeta unida

---
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-650
release: no
toca: YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Atributos.swift, YalaWidgets/Resources/, YalaTests/LiveActivityCuentaRegresiva/, tickets/done/liveactivity-cuenta-regresiva-y-texto-tarjeta-unida.md
---

## Contexto

Sale de la auditoría de Live Activities y notificaciones de gastos (card YAL-625, PR #1610; documento en `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/index.html`, nota en `tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`: léelos). El 20-dic-2026 Jürgen pidió encolar todos los hallazgos en piezas chicas, sin lotes grandes (t2488u). El 21-dic-2026 aprobó las 6 opciones recomendadas de la auditoría (1B, 2A, 3B, 4A, 5A, 6C) y pidió encolar en piezas chicas todo lo pendiente y los casos borde recomendados (t2493u). Las piezas P1–P6 ya están mergeadas en 2.4 (P1 Guardar de Apple Pay comprueba repetidos, P2 la Bandeja cierra las tarjetas, P3 tocar una gemela cierra la otra, P4 observabilidad del cierre sin permiso, P5 la app reintenta el permiso de cierre, P6 wrangler). Esta es la pieza **cuenta regresiva y textos**, separada de la card madre YAL-628.

Decisiones aprobadas que aplican aquí: 1B, cuando Apple Pay y el correo se cruzan la tarjeta unida lleva solo «Aprobar en Yala»; 2A, los 5 minutos cuentan desde el primer aviso; 3B, una sola notificación con los datos de los dos; 4A, si se tocó la tarjeta sin guardar se van tarjeta y notificación, como hoy; 5A, si el correo llega cuando la tarjeta de Apple Pay ya se fue, no se abre otra y el gasto se completa en la Bandeja en silencio; 6C, primero el permiso de cierre con solo la sesión y límite por cuenta, después los canales de difusión de iOS 18.

Reglas de Jürgen que guían todo: Apple Pay y el correo del mismo gasto dan una tarjeta y una notificación; la tarjeta dura 5 minutos como máximo y recién después sale la notificación, solo si el gasto no se guardó; si se guardó, no queda ni tarjeta ni notificación.

La auditoría propone una cuenta regresiva «Se va en 4:58» con el temporizador del sistema, que deja claro que la tarjeta dura 5 minutos sin gastar push (referencia de Temu en Mobbin), y un título para la tarjeta completada por el correo. Los nombres propuestos («Confirmado por BCP», «Gasto por aprobar») pasan por la guía de voz antes de entrar.

## Qué se pide

1. En las tarjetas de Apple Pay y del correo, mientras esperan, muestra «Se va en m:ss» con un temporizador del sistema hasta el final de sus 5 minutos (el `staleDate`). Cuando la tarjeta ya enseñó su resultado, no la muestres.
2. Si el estado trae la marca de tarjeta unida (Apple Pay + correo), muestra el título de tarjeta completada y la marca, sin botones de guardar (decisión 1B). Si no la trae, la tarjeta se ve como hoy.
3. Revisa los textos nuevos con `docs/planning/BRAND-VOICE.md` y tradúcelos en los idiomas de `YalaWidgets/Resources/`.
4. Que quepa con texto grande.
5. Tests en `YalaTests/LiveActivityCuentaRegresiva/`. Capturas de antes y después. Nota de cierre en `tickets/done/liveactivity-cuenta-regresiva-y-texto-tarjeta-unida.md`.

## Qué NO hay que tocar

- La lógica de abrir, cerrar o unir tarjetas y el servidor.
- Las tarjetas de pagos planificados, presupuesto y voz.
- Solo se escriben los archivos de `toca:` (y los índices generados que el cierre exige).
- **No desplegar** el Gateway ni tocar Cloudflare, Supabase, APNs o CloudKit Producción, ni aplicar migraciones en producción.

## Reglas de trabajo

- Commits y PR **sin firma de IA** (nada de «Generated with…» ni coautorías de herramientas).
- Arranca sobre la rama base `2.4`. Deja el PR en **auto-merge apenas queda abierto, con el CI en marcha**, sin esperar al CI ni al merge de otro PR; si hace falta ponerte al día, **haz un único rebase sobre origin/2.4** antes de abrir el PR. Otras piezas de esta auditoría están encoladas y pueden tocar archivos cercanos: no esperes su PR; rebasa una vez sobre origin/2.4 antes de abrir el tuyo.
- Tienes permiso explícito para usar un **segundo simulador** o el **iPhone 14 de QA** por DeviceMCP si hace falta validar (tope: 2 simuladores en la Max, 1 en la Mini).
- Con pruebas de la app: compila una vez con `xcodebuild build-for-testing` y corre las pruebas filtradas con `test-without-building`; la suite completa, una sola vez antes del PR.
- **Prohibido desplegar** a producción desde la sesión.
- Cierra con `/cerrar-total`.

## Cómo se sabe que está bien

- Las tarjetas de Apple Pay y del correo muestran la cuenta regresiva hasta sus 5 minutos, y la tarjeta unida muestra su título y solo «Aprobar en Yala».
- Capturas de antes y después en la card. Tests y compilación de la extensión en verde.

## Paso 0

Medido antes de escribir (21-dic-2026, árbol en `origin/2.4` = 8b828a657):

- **La vista de la tarjeta no recibe el `staleDate`.** `ActivityViewContext` (SDK de WidgetKit) solo trae `activityID`,
  `attributes`, `state` e `isStale`. La hora de fin tiene que viajar en los atributos o en el estado.
- **El servidor no manda ninguna marca de tarjeta unida.** `estadoApplePayCompletado` (gateway) copia el estado
  confirmado que dejó la app (título «El banco lo confirmó») y pone un solo «Aprobar en Yala»; su encargo dejó la píldora
  «Apple Pay + correo» fuera porque el servidor no traduce.

Decisiones (asumidas, sin preguntar salvo donde se dice):

1. **La hora de fin va en los atributos, `seVaEn` (segundos desde 1970, como `vencimiento` del pago).** Es fija desde el
   primer aviso (decisión 2A) y la tarjeta de Apple Pay que la app reabre al cambiar de estado conserva sus atributos.
   En Apple Pay la pone el propio atributo al crearse (`ahora + 5 min`, como la `mascota`), así que no hace falta tocar
   el gestor. En el correo el campo queda en el contrato y vacío: lo abre el servidor, que esta pieza no toca. Sin
   `seVaEn`, la tarjeta se ve como hoy.
2. **La marca es `unida: Bool?` en el estado.** Con ella la tarjeta pone el título de completada («El banco lo confirmó»,
   el texto que ya existe y ya está traducido, en vez de «Confirmado por BCP»: la tarjeta no conoce el banco y la guía de
   voz no pide otro), la píldora «Apple Pay + correo» y deja solo el botón que abre Yala. Los dos textos los pone la
   extensión: el servidor solo tiene que mandar `unida: true`. Sin la marca, como hoy.
3. **«Se va en m:ss» con `Text(timerInterval:countsDown:)`**, el mismo contador que ya usa la voz (con `.timer` la
   pantalla bloqueada lo resumía a «<1 minuto»). Se esconde con el resultado puesto (`terminado`), con la tarjeta pasada
   de tiempo y sin `seVaEn`.
4. Lo que falta del servidor (mandar `seVaEn` al abrir la del correo y `unida: true` al completar la de Apple Pay) va a
   una card aparte (YAL-660): el encargo prohíbe tocar el servidor.
5. **Decidido por el bot (opción A):** el `toca:` suma solo `LiveActivities24PruebaUI.swift` (solo DEBUG), únicamente
   para dos casos de demo nuevos, `applepay-unida` y `correo`, con los que se sacan las capturas de después. Ninguna
   sesión viva ni PR abierto contra 2.4 lo tenía. Sin efecto en producción.
