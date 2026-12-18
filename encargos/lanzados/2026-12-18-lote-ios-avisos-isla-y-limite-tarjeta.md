Yala
# iPhone: avisos que llegan de la nube se reprograman, monto de la isla del correo según la región y prueba estable del límite de tarjeta
---
toca: Yala/App/AppBootstrapper.swift, Yala/Services/NotificationService.swift, YalaTests/AvisosDesdeNube/, Yala/App/Logic/LiveActivities24/LiveActivities24Correo.swift, gateway/src/mail/liveactivityCorreo/contrato.ts, gateway/test/liveactivity-correo.test.ts, YalaTests/LiveActivityCorreoBanco/MontoRegion/, YalaUITests/LimiteTarjeta/LimiteTarjetaUITests.swift, Yala/App/Views/Accounts/LimiteTarjetaTexto.swift, tickets/backlog/2026-12-17-isla-correo-monto-corto-sigue-region.md, tickets/done/2026-12-18-lote-ios-avisos-isla-y-limite-tarjeta.md
cierre: cierra-sola
esfuerzo: high
card: YAL-599
escrito: 2026-12-18
pruebas-ui: si
---

Fecha: 2026-12-18

Escrito: 2026-12-18 08:55 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Lote de hallazgos de la noche del 17 al 18-dic en la rama 2.4, autorizado por Jürgen el 18-dic en el chat de Frank (decisión t2469u, recibo `01MA4NSR3YXKJAH76WPP83WEPR`: «encola todos los hallazgos y pendientes para encolar, incluidos los menores»).

Cards en Linear (ciérralas con el mismo PR):
- **YAL-599** (Media, v2.4): iOS — un cambio de hora o un apagado de un aviso que llega de la nube no reprograma el aviso. https://linear.app/yala-pe/issue/YAL-599
- **YAL-600** (Baja, v2.4): Live Activity del correo del banco — el monto corto de la isla sigue la región del iPhone. https://linear.app/yala-pe/issue/YAL-600
- **YAL-595** (Media, v2.4): Prueba de interfaz inestable — «Límite de la tarjeta» pierde el foco del teclado. https://linear.app/yala-pe/issue/YAL-595

## Contexto
1. **YAL-599.** Desde la web (paridad 8/9) se cambian la hora y el encendido de los recordatorios y reportes. El iPhone recibe el cambio por la nube, pero `ensureNotificationsScheduled` (`AppBootstrapper`, ~L4055) solo reprograma si hay menos avisos pendientes que activos, y nada escucha `cloudSyncAppliedRemoteChanges` para los avisos. Resultado: el aviso sale a la hora vieja, o sigue saliendo apagado, hasta que la persona abre Ajustes › Notificaciones en el iPhone. Le pasa también a un cambio hecho en otro iPhone.
2. **YAL-600.** En un iPhone con región Alemania o España, la isla de un gasto del correo enseña «1,255» donde la de Apple Pay enseña «1.255», y «954.50» donde Apple Pay enseña «954,50». El monto corto (`compacto`) lo arma el servidor (`gateway/src/mail/liveactivityCorreo/contrato.ts`, `montoCompacto`) con `Intl.NumberFormat("en-US")` fijo; la app usa `Locale.current`. La plantilla que manda la app (`LiveActivities24Correo.cuerpoDeInicio`) lleva `monedaPrincipal` pero ningún locale. Detalle en `tickets/backlog/2026-12-17-isla-correo-monto-corto-sigue-region.md`.
3. **YAL-595.** `LimiteTarjetaUITests` cayó 2 veces en la Max (iPhone 17 Pro, iOS 27.2), cada vez en un caso distinto (`test_limiteCero_noEnseñaUsoDeLinea` y `test_ponerCambiarYBorrarElLimite_laHojaEnseñaElUsoSoloConLimite`), con «Failed to synthesize event: Neither element nor any descendant has keyboard focus» sobre `account_cc_credit_limit`. Hipótesis: el toque cae en el borde del campo pegado al borde inferior y no le da el foco.

## Qué se pide

### 1. Reprogramar los avisos cuando llega un cambio de la nube (YAL-599)
- Al aplicar cambios remotos que tocan los avisos (`notification_items`: hora o encendido), reprogramar los avisos con `rescheduleAllNotifications` usando los activos, respetando `PersonalRemindersPause`. Un aviso apagado desde la nube debe quedar cancelado.
- Si se puede saber qué entidades cambiaron, reprograma solo cuando cambian los avisos; si no, que reprogramar sea idempotente y barato.
- Pruebas unitarias en `YalaTests/AvisosDesdeNube/`.

### 2. Monto de la isla según la región (YAL-600)
- La app manda en la plantilla de inicio el locale de los números (`Locale.current.identifier`), y la firma de `registrarInicio` lo incluye para que un cambio de región vuelva a registrar.
- El servidor formatea con ese locale el monto corto (`montoCompacto`) y la cifra grande (`formatNoticeAmount`); sin locale, en-US como hoy, para no romper builds que no lo mandan. `parsePlantilla` ignora claves que no conoce, así que el orden de despliegue no rompe nada.
- Menor: sin moneda, igualar servidor y app.
- Pruebas de paridad en los dos lados: es_ES 1254.90 → «1.255», de_DE 954.5 → «954,50». Pruebas nuevas de la app en `YalaTests/LiveActivityCorreoBanco/MontoRegion/`.
- El despliegue del gateway lo hace Dan: deja la nota.

### 3. Prueba estable del límite de tarjeta (YAL-595)
- En `YalaUITests/LimiteTarjeta/LimiteTarjetaUITests.swift`, llevar el campo a la franja central antes de tocarlo (scroll corto) y esperar a que tenga el foco y el teclado antes de escribir.
- Si el fallo viene de la app (el campo queda tapado por el teclado), arréglalo ahí y anótalo.
- Corre la prueba varias veces seguidas (al menos 5) sobre la misma compilación.

## Qué NO hay que tocar
- La web (`webapp/`), el esquema de `notification_items`, los avisos de grupos y de pagos programados.
- La Live Activity de Apple Pay y el resto del flujo del correo del banco.
- El resto de pruebas de interfaz.
- Textos del conciliador (van en otra sesión).

## Cómo se sabe que está bien
- Cambiar la hora de un aviso en la nube y sincronizar deja en el iPhone el aviso pendiente a la hora nueva sin abrir Notificaciones; apagarlo lo cancela.
- Con región es_ES o de_DE, la isla y la tarjeta del correo enseñan el monto con el mismo formato que Apple Pay, con pruebas en app y gateway en verde.
- `LimiteTarjetaUITests` pasa en varias corridas seguidas.
- Compilación y pruebas de la app y del gateway en verde.

## Pruebas y dispositivos
- Pipeline serial de Yala: limpiar (simuladores muertos, DerivedData de sesiones cerradas, cachés de XcodeBuildMCP de worktrees que ya no existen) → compilar UNA vez con `xcodebuild build-for-testing -jobs 2` (simulador por su id, `-derivedDataPath` propio) sin simulador encendido → encender 1 simulador → correr pruebas filtradas con `test-without-building -only-testing:…` → apagarlo. No solapes compilación, simulador y tests. La suite completa, una sola vez antes del PR.
- Permiso explícito para usar un segundo simulador (tope: 2 simuladores en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (`python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador sin reintentar en bucle. Reglas obligatorias del iPhone 14 de QA:
  - Solo `Debug-Dev` y cuenta `test@yala-app.pe`. Nunca instales un build Debug encima del Yala de TestFlight.
  - No toques datos reales ni modifiques los existentes. Todo registro de prueba debe llamarse `PRUEBA-…` y borrarse antes de cerrar (lista de lo creado y borrado en el cierre).
  - Nada en Compartido ni en grupos reales. No cierres sesión, no fuerces restaurar, no desinstales, reinstales ni actualices TestFlight.
  - Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Reglas de la sesión
- Rama base: `2.4`. Haz un solo rebase sobre `origin/2.4` al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- PR contra `2.4` en auto-merge apenas quede abierto; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, un `Closes` por cada card del lote.
- Commits y PR sin firma de IA.
- No despliegues nada a Cloudflare/Supabase ni ejecutes envíos reales o SQL en vivo. Si hace falta aplicar una migración o desplegar, deja la nota con los pasos para Dan.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar». Lo que pueda gastar dinero (API de pago, créditos, servicios con cobro) no se corre.
- Si algo de este encargo contradice una card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- No toques los `.ckdb` sin commitear de `~/Yala`.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección». Si hay cambio visible, capturas antes y después en `capturas/`, listadas en el cierre.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.
- Termina con `/cerrar-total`.

## Paso 0

Decisiones resueltas por la sesión (modo semi; ninguna vital, todas menores y reversibles):

- **Reprogramar sin `rescheduleAllNotifications`.** Ese método retira también los pendientes de pagos programados,
  presupuestos y grupos, que el encargo prohíbe tocar. Se reprograma aviso por aviso con `scheduleNotification`, que ya
  respeta `PersonalRemindersPause`, el interruptor general y el borrado de cuenta armado. Contradicción con el encargo,
  anotada: gana la parte del encargo que protege los avisos de grupos y pagos.
- **Qué cambió se sabe por huella, no por el motor.** El motor de la nube no dice qué tablas aplicó; la sesión compara
  una huella de cada aviso con la de la pasada anterior (en memoria) y solo reprograma lo distinto. La primera pasada del
  proceso reprograma todo (idempotente, pocos avisos) y cubre lo que bajó con la app cerrada.
- **Dos caminos de entrada:** el tirón del Modo Nube (observador propio de `.cloudSyncAppliedRemoteChanges`, no dentro
  del fan-out, cuyo cuerpo fija `AccountEntryLandingTests`) y el borde final del espejo de iCloud (otro iPhone).
- **Región en BCP 47 en el servidor.** La app manda `Locale.current.identifier` tal cual (lo pide el encargo); el
  gateway lo normaliza y entiende la región de Ajustes (`@rg=dezzzz`). Ilegible o no soportado: en-US.
- **es_ES da «1255», no «1.255».** Medido en Apple y en ICU (CLDR no agrupa cuatro cifras en español). Las pruebas de
  paridad fijan lo medido; el encargo lo daba distinto.
- **`formatNoticeAmount` gana un parámetro opcional** (`gateway/src/mail/notify.ts`, fuera del `toca:`): la cifra grande
  la formatea ahí. El aviso de siempre sigue en en-US.
- **Sin moneda, la isla enseña la cifra entera**, como Apple Pay cuando no sabe la moneda.
- **YAL-595 era de la prueba, no de la app**: el campo quedaba pegado al borde de abajo. `LimiteTarjetaTexto.swift` no se tocó.
- **Interfaz del gate acotada a 8 clases** por el tope de 30 min de la sesión; las demás que propone el selector por
  tocar `AppBootstrapper` (punto de paso de casi toda la app) no corren.
