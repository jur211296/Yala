Yala
# Apple Pay no abre otra tarjeta si ya hay una del correo del mismo gasto

---
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-646
release: no
toca: Yala/App/Intents/QuickExpenseIntent.swift, Yala/App/Logic/LiveActivities24/LiveActivities24ApplePay.swift, Yala/App/Logic/LiveActivities24/LiveActivities24Correo.swift, YalaTests/LiveActivityUnionApplePay/, tickets/done/liveactivity-app-applepay-completa-tarjeta-correo.md
---

## Contexto

Sale de la auditoría de Live Activities y notificaciones de gastos (card YAL-625, PR #1610; documento en `docs/propuestas/2026-12-20-auditoria-live-activities-notificaciones/index.html`, nota en `tickets/done/maquetas-auditoria-live-activities-y-notificaciones.md`: léelos). El 20-dic-2026 Jürgen pidió encolar todos los hallazgos en piezas chicas, sin lotes grandes (t2488u). El 21-dic-2026 aprobó las 6 opciones recomendadas de la auditoría (1B, 2A, 3B, 4A, 5A, 6C) y pidió encolar en piezas chicas todo lo pendiente y los casos borde recomendados (t2493u). Las piezas P1–P6 ya están mergeadas en 2.4 (P1 Guardar de Apple Pay comprueba repetidos, P2 la Bandeja cierra las tarjetas, P3 tocar una gemela cierra la otra, P4 observabilidad del cierre sin permiso, P5 la app reintenta el permiso de cierre, P6 wrangler). Esta es la pieza **pieza de unión en el teléfono (decisiones 1B y 2A) y caso borde «completar la tarjeta»**, separada de la card madre YAL-628.

Decisiones aprobadas que aplican aquí: 1B, cuando Apple Pay y el correo se cruzan la tarjeta unida lleva solo «Aprobar en Yala»; 2A, los 5 minutos cuentan desde el primer aviso; 3B, una sola notificación con los datos de los dos; 4A, si se tocó la tarjeta sin guardar se van tarjeta y notificación, como hoy; 5A, si el correo llega cuando la tarjeta de Apple Pay ya se fue, no se abre otra y el gasto se completa en la Bandeja en silencio; 6C, primero el permiso de cierre con solo la sesión y límite por cuenta, después los canales de difusión de iOS 18.

Reglas de Jürgen que guían todo: Apple Pay y el correo del mismo gasto dan una tarjeta y una notificación; la tarjeta dura 5 minutos como máximo y recién después sale la notificación, solo si el gasto no se guardó; si se guardó, no queda ni tarjeta ni notificación.

Caso Granja Azul: el correo del BCP llega en el mismo minuto que el pago con Apple Pay y el atajo de Apple Pay abre su propia tarjeta sin mirar si ya hay una del correo (`QuickExpenseIntent.swift`, hacia las líneas 235-247). P3 ya sabe reconocer tarjetas gemelas (`LiveActivities24TarjetaGemela` en `LiveActivities24Puente.swift`).

## Qué se pide

1. Antes de abrir la tarjeta de Apple Pay, busca una tarjeta del correo viva del mismo gasto, con la misma regla de gemelas de P3 (borrador compartido si existe; si no, mismo importe, misma moneda y comercio parecido; uno a uno o nada).
2. Si la hay, no abras la tarjeta de Apple Pay: completa la del correo con los datos de las dos (nombre limpio, cuenta y categoría del correo, y la marca de que hubo Apple Pay) y deja como único botón «Aprobar en Yala» (decisión 1B).
3. Los 5 minutos cuentan desde que salió la primera tarjeta, la del correo (decisión 2A): no reinicies la cuenta ni el `staleDate`.
4. La notificación de respaldo de Apple Pay no se programa aparte: queda una sola, la de ese gasto.
5. Si hay duda sobre cuál es la pareja, abre la de Apple Pay como hoy.
6. El registro del pago en el servidor sigue igual.
7. Tests en `YalaTests/LiveActivityUnionApplePay/`. Nota de cierre en `tickets/done/liveactivity-app-applepay-completa-tarjeta-correo.md`.

## Qué NO hay que tocar

- El servidor/Gateway y la extensión de widgets, salvo necesidad estricta.
- El «Guardar» de Apple Pay (P1) y el cierre de gemelas al tocar (P3).
- Los textos nuevos pasan por `docs/planning/BRAND-VOICE.md`.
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

- Con una tarjeta del correo viva, un pago con Apple Pay del mismo gasto no abre una segunda tarjeta: la del correo queda completada, con solo «Aprobar en Yala», y se va a los 5 minutos de haberse abierto.
- Sin tarjeta del correo, o con duda, Apple Pay abre la suya como hoy.
- Tests nuevos y suite de Live Activities en verde. PR a 2.4 con ticket en tickets/done/.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **Quién manda la única notificación.** La del servidor al vencer la tarjeta del correo (`cerrarTarjetasCorreoVencidas`). Medido: el registro tardío de Apple Pay (`/mail/applepay-pendiente`) no la calla, solo calla correos que llegan después. El pago absorbido no programa su respaldo. Su texto es el del correo (cuenta, categoría y comercio limpio); juntar los datos de los dos en ese texto exige tocar el gateway y queda fuera.
2. **Pareja.** La regla pura de P3 (`LiveActivities24TarjetaGemela.gemela`), con el pago nuevo como candidato y las tarjetas de Apple Pay que ya están en pantalla. El pago acaba de entrar en la cola y aún no tiene borrador, así que el vínculo es siempre `.noSe`: decide la regla fuerte, uno a uno. No se drena la cola antes de decidir, para no cambiar el aviso de unión de hoy.
3. **Tarjeta viva** = activa, sin resultado y antes de su `staleDate`. Si ya pasó su hora, el pago sigue como hoy.
4. **Una tarjeta del correo completa a un solo pago.** Se apunta en el App Group durante 1 h. Un segundo pago igual abre la suya.
5. **Qué enseña.** Lo que ya traía el correo, más una píldora «Apple Pay» (nombre de marca, sin traducir, sin texto nuevo que pase por BRAND-VOICE) y un único botón «Aprobar en Yala» (`boton.completar`, el que ya existe). La actualización conserva `staleDate`: no se usa `LiveActivities24Gestor.actualizar`, que la reinicia.
6. **Orden en el atajo.** Después de arrancar el registro en el servidor (que sigue igual) y antes del aviso de unión y de abrir la tarjeta de Apple Pay.
7. Al borrar la cuenta se borra también el apunte (`LiveActivities24Correo.borrarTodo`).
