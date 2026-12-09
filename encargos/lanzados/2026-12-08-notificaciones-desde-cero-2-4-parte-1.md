Yala
# Notificaciones 2.4 desde cero (parte 1 de 3): avisos que piden algo, silencio de noche y avisos en la Bandeja
---
toca: Yala/Services/NotificationService.swift, Yala/Services/ReportNotificationService.swift, Yala/Services/ScheduledPaymentNotificationService.swift, Yala/Services/Groups/GroupNotificationService.swift, Yala/Models/NotificationItem.swift, Yala/App/ViewModels/NotificationsSettingsViewModel.swift, Yala/App/Views/Settings/NotificationsSettingsView.swift, Yala/App/Views/Settings/NotificationEditorSheet.swift, Yala/App/Views/Inbox/InboxView.swift, Yala/App/Views/Inbox/Avisos24/, Yala/App/Logic/Avisos24/, Yala/App/Services/ScheduledPaymentDraftService.swift, YalaNotificacionSinDuplicar/NotificationService.swift, gateway/src/groups/notice.ts, gateway/src/groups/types.ts, gateway/test/groups.avisos24.test.ts, YalaTests/NotificationsSettingsViewModelTests.swift, YalaTests/NotificationItemTests.swift, YalaTests/ScheduledPaymentNotificationServiceTests.swift, YalaTests/ReportNotificationServiceTests.swift, YalaTests/GroupNotificationServiceTests.swift, YalaUITests/Flows/NotificationsSettingsUITests.swift, YalaTests/Avisos24/, YalaUITests/Avisos24/, docs/propuestas/notificaciones-2-4/NOTA.md, capturas/2026-12-08-notificaciones-2-4-parte-1/, tickets/backlog/2026-12-07-maquetas-notificaciones-2-4.md, tickets/done/2026-12-08-notificaciones-2-4-parte-1.md, Yala/Resources/de en-GB en es-419 es-AR es-ES es fr it ja nl pl pt-BR pt-PT pt zh-Hans.lproj/Avisos24.strings
esfuerzo: high
cierre: cierra-sola
card: tablero-notificaciones-2-4-construir-el-diseno-e-d8xd
---

Pedido de Jürgen (8-dic, 06:35 Lima, t2317u): sobre las maquetas de «Notificaciones desde cero», **elige todas las opciones recomendadas** y pide **MUCHO esfuerzo en el diseño**: que la app se vea bien y acorde al resto de la app, que las notificaciones sean lo más intuitivas y útiles posible, y que el texto siga la voz de marca. Esta sesión **construye** lo elegido. Es la parte 1 de 3 (ver «Cómo se divide»).

Cards que cubre (enlázalas al PR): `tablero-notificaciones-2-4-construir-el-diseno-e-d8xd` (la de arriba), `tablero-redisenar-las-notificaciones-desde-cero-b4jc` y `tablero-2-2-notificaciones-dentro-de-la-bandeja-yl22`. Si al terminar una card queda cubierta del todo, pásala según el cierre; si queda algo (lo de la parte 2 o 3), comenta qué y por qué, sin cerrarla.

## Lo que Jürgen eligió (todo lo recomendado; no lo cambies ni lo reinterpretes)
Propuesta **B1** del artifact https://claude.ai/artifact/C8Ca4CspvxCHPKR8NLiciL (fuente: `docs/propuestas/notificaciones-2-4/index.html` y `NOTA.md`, en `origin/2.4`; ticket: `tickets/backlog/2026-12-07-maquetas-notificaciones-2-4.md`):
1. **Qué avisos existen:** solo suena lo que **pide algo de ti** (B). Suenan: gasto capturado por revisar, pago automático listo para aprobar, pago que vence hoy o vencido, pago de la tarjeta, alguien que pide entrar al grupo, gasto del grupo donde te toca pagar, deuda que espera, presupuesto al 100 %, la prueba de Pro y el error del atajo. Lo informativo (informes, presupuesto al 50–90 %, actividad del grupo que no te toca, «te pagaron», pagos en N días) **no suena** y vive en la Bandeja.
2. **Frecuencia:** solo lo importante al momento.
3. **Horas de silencio:** **22:00 a 7:00 por defecto**, editable. Lo de la noche llega a las 7:00 sin sonar.
4. **Desde la notificación:** **aprobar eligiendo cuenta y subcategoría.** Esa pieza (la vista ampliada con chips) es la **parte 2**. En esta parte 1 queda lo que la prepara: el aviso nuevo del pago automático, las categorías de botones fijos y la regla «Aprobar solo si el borrador está completo».
5. **Avisos en la Bandeja:** **sección fija arriba** de la Bandeja (Bandeja › Avisos), con punto de no leído y «Ver los N».
Además, del ticket: interruptor general y lista corta de interruptores en Perfil › Notificaciones; el pago automático avisa (hoy no lo hace); y el **lenguaje visual de los avisos** de la maqueta: tres niveles, **acción** (índigo `#5457E8` / `#8E91FF`, fondo `#ECECFD` / `#24254A`), **saber** (ámbar `#A86400` / `#FFB547`, fondo `#FFF1DB` / `#3A2A10`) y **registro** (gris `#5E6272` / `#A3A7B7`, fondo `#EDEEF2` / `#26282F`); confirmación en verde y error en rojo; tarjeta con ícono de nivel en cuadro de 30 pt, título, una línea de contexto, punto índigo si no se leyó y hasta dos botones. **Esos hex son los de la maqueta: mapéalos a los colores y componentes que la app ya usa** (ver «Diseño primero»); no metas colores nuevos si la app ya tiene uno equivalente, y dilo en el cierre.

## Diseño primero (lo que más le importa a Jürgen)
Antes de escribir lógica, deja el diseño resuelto y revisado en pantalla, y vuelve a él al final. La vara es: **se ve como el resto de Yala** y se entiende sin explicación.
1. Mira cómo se ven hoy la Bandeja, Perfil › Notificaciones y las hojas y tarjetas de Ajustes (en el simulador, claro y oscuro). Reutiliza los componentes, espaciados, tipografías, íconos y colores que ya existen en la app; no inventes un estilo paralelo. Si falta un componente, créalo con el mismo lenguaje de los vecinos.
2. Toma las capturas **antes** (estado de hoy) de: Perfil › Notificaciones, la Bandeja, y cómo se ve un aviso de hoy (si el simulador no muestra el banner, usa la captura de la maqueta `docs/propuestas/notificaciones-2-4/img/actual-*.jpg` y dilo).
3. Construye las pantallas y compáralas con la maqueta **y con las pantallas vecinas**. Revisa cada una en: claro y oscuro; letra grande (hasta los tamaños de accesibilidad); iPhone SE y Pro Max; VoiceOver (etiquetas que dicen qué es y qué pasa al tocar); reducir movimiento; toques de al menos 44 pt; idiomas largos (alemán y francés no cortan ni se pisan); estados vacío, con avisos sin leer, con un aviso de pago vencido, error y con las notificaciones de iOS apagadas («Abrir Ajustes»). Corrige lo que se vea apretado, desalineado o distinto de la app antes de seguir.
4. Capturas **después** de todo lo anterior en `capturas/2026-12-08-notificaciones-2-4-parte-1/` (`antes-*.png` y `despues-*.png`, claro y oscuro), y van en el artifact del cierre como antes y después.
5. **Útil e intuitivo:** cada aviso dice qué pasó o qué falta en el título, lleva el monto con moneda y dos decimales, y termina con el verbo de lo que hay que hacer; el toque lleva al lugar exacto (el borrador, el pago, el grupo); los avisos que se quitan del sonido no se pierden (están en la Bandeja). Si ves una forma de que sea más claro **sin cambiar lo elegido**, hazla y anótala en «Decidido sin consultar».

## Texto: voz de marca y palabras simples
Todo texto nuevo sigue `docs/planning/BRAND-VOICE.md` (§2.1 tuteo y conversacional, §2.2 conceptos con explicación breve, §2.3 español neutro, §2.4 nunca regañar, §4.2 y §4.4 avisos y errores, §8 frases prohibidas: nada de «Debes» / «Tienes que», «Es fácil» / «Es simple», «transacción»; «registro» para lo que la persona apunta, «moneda» y no «divisa»; §10 lista de comprobación) y `docs/glosario.md` (`grep -i <término>`, no entero). **Palabras simples**: nada que solo entienda quien ya usa Yala sin una explicación corta la primera vez. Sin emoji en el título; uno como mucho al inicio del cuerpo; fechas concretas («desde el 2 de noviembre»), no «hace semanas»; una negativa nunca en la pantalla bloqueada. Los textos van en una tabla nueva `Avisos24.strings` en los 16 idiomas (los archivos están en el `toca:`; no toques `Localizable.strings`: lo usa otra sesión). Pon en el cierre una tabla corta «texto de la maqueta → texto final» si cambiaste alguno, con la regla de la voz de marca que lo respalda.

## Qué se construye (lote 1, tamaño M; sigue el ticket)
- **Inventario y nivel de cada aviso:** modelo de nivel por tipo (acción, saber, registro) y `interruptionLevel` (pasivo, activo; urgente solo para «vence hoy»). Lógica pura en `Yala/App/Logic/Avisos24/`.
- **Filtro por tipo antes de `center.add`** en el servicio de notificaciones; `willPresent` ya no enseña todo con banner y sonido: respeta el nivel. Lo informativo se guarda para la Bandeja y no suena.
- **Silencio** 22:00–7:00 por defecto, editable; lo local se aplaza al fin del silencio y llega sin sonar a las 7:00. **Push de Grupos de noche:** primero intenta resolverlo en el teléfono (la extensión de servicio `YalaNotificacionSinDuplicar` puede bajarlo a pasivo si el horario viaja por el App Group). Solo si hace falta servidor (que el horario viaje al gateway para mandarlo pasivo o retenerlo), deja el cambio escrito en `gateway/src/groups/` con su prueba y la nota «Para Dan»; **no lo despliegues**.
- **Ajustes:** Perfil › Notificaciones con interruptor general, la lista corta de B1 y las horas de silencio; aviso de iOS apagado con «Abrir Ajustes». **Migración:** quien ya tenía un informe o recordatorio encendido lo conserva (el «Resumen del día» sigue llegando tras actualizar).
- **Aviso nuevo del pago automático** al crear su borrador (`ScheduledPaymentDraftService.createDraft`): «Netflix · S/ 44.90 listo para aprobar», con destino a ese borrador en la Bandeja e identificador `draft-<id>` (se limpia al resolver el borrador, como los demás de borrador; mira `NotificacionesQueSeLimpian`).
- **Bandeja › Avisos:** modelo de aviso guardado (tipo, nivel, texto, destino, leído), sección fija arriba con punto de no leído y «Ver los N». **Guárdalos sin tocar el esquema de CloudKit**: un almacén local de la app (por ejemplo un archivo en el contenedor de la app o el App Group), no el modelo sincronizado, y dilo en «Decidido sin consultar». No toques `SwiftDataConfiguration.swift`; si crees que hace falta, avisa con `BLOQUEANTE:`. Mira antes `AvisosDeBandeja`, `ResumenBandeja` y `BandejaIAAviso`, que ya existen, y reutiliza lo que sirva.
- **Botones fijos** en capturas y pago automático: «Aprobar» con lo sugerido (con Face ID si el teléfono está bloqueado), «Recordar en 1 hora» y «Cambiar en Yala». **«Aprobar» solo si el borrador está completo** (cuenta y subcategoría). Registra las categorías de notificación para que la parte 2 solo añada la vista ampliada.
- **Fuera de esta parte:** la vista ampliada con chips de cuenta y subcategoría (parte 2) y el reloj de la deuda atrasada (parte 3).

## Criterios de aceptación
- [ ] Con los ajustes de fábrica, un día con los eventos del artifact hace sonar 8 avisos, no 14.
- [ ] Informes, presupuesto bajo el 100 % y actividad de grupo que no te toca aparecen en Bandeja › Avisos y no suenan.
- [ ] Entre 22:00 y 7:00 no suena nada; lo de la noche se entrega a las 7:00 en silencio.
- [ ] El interruptor general apaga todo; con iOS apagado los ajustes lo dicen y ofrecen «Abrir Ajustes».
- [ ] Un pago planificado que crea su borrador manda «Netflix · S/ 44.90 listo para aprobar»; tocarlo abre ese borrador.
- [ ] Un borrador sin cuenta o sin subcategoría no ofrece «Aprobar» en la notificación.
- [ ] Quien tenía «Resumen del día» encendido lo sigue recibiendo tras actualizar.
- [ ] Todas las pantallas nuevas pasan la revisión de «Diseño primero» y se ven como el resto de la app, en claro y oscuro.
- [ ] Todo texto nuevo está en los 16 idiomas y cumple la voz de marca.

## Pruebas
Unit: clasificación tipo → nivel → suena o va a la Bandeja; aplazamiento por silencio (bordes 21:59, 22:00, 6:59, 7:00, cambio de día); migración de ajustes; «Aprobar» solo con borrador completo. XCUITest (en `YalaUITests/Avisos24/`): ajustes (general, lista, silencio); Bandeja › Avisos con no leídos, vacío y pago vencido; el toque del aviso del pago automático abre el borrador (`-uitest-notification-tap-link`). No toques `Yala/App/UITestHooks.swift` (es de todos): siembra los datos de la prueba desde archivos nuevos de `Yala/App/Logic/Avisos24/`; si no alcanza, `BLOQUEANTE:`. iPhone 14 por DeviceMCP (no bloquea el merge): acciones con el teléfono bloqueado y Grupos de noche, sin crear datos en Compartido ni en grupos.

## Cómo se divide (decidido por Frank por tamaño)
Son tres sesiones, un PR cada una, en orden: **parte 1** (esta: avisos, silencio, ajustes, aviso del pago automático, Bandeja y botones fijos), **parte 2** (la vista ampliada de la notificación que aprueba eligiendo cuenta y subcategoría; es un target nuevo y depende de esta) y **parte 3** (el reloj del recordatorio de deuda: toca el esquema de Grupos y pide despliegue de Dan, y va después de los lotes de Grupos de 2.4). Encargos de las partes 2 y 3 en `~/Claude/entregas/2026-12-08-construir-2-4/`.

## Qué NO hay que tocar
Nada fuera del `toca:`: ni `Localizable.strings`, ni `UITestHooks.swift`, ni la Bandeja de borradores (`InboxDraftRowView.swift`, `InboxDraft.swift`: los usa la sesión de decisiones de Grupos), ni el proyecto de Xcode, ni el esquema de CloudKit.

## Cómo trabajar
- Base: la rama `2.4`. Worktree propio desde `origin/2.4` y PR contra `2.4`. Antes de las pruebas finales, mira si hay otro PR de 2.4 todavía en CI; si lo hay, espera a que entre y rebasa una sola vez sobre `origin/2.4` con el simulador apagado; si ese CI falla, no esperes: rebasa con lo que haya y sigue. Al terminar, deja el PR en cola de auto-merge y cierra **sin esperar al CI**. Commits y PR van **sin firma de IA**.
- Simuladores permitidos (límite: 2 en la Max, 1 en la Mini). Tienes permiso para un segundo simulador (donde el tope lo deje) o para el iPhone 14 de QA por DeviceMCP. Pipeline serial en la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender uno, probar y capturar, apagarlo. Antes de compilar mira la carga: si otra sesión compila en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga los simuladores que abriste.
- Pruebas solo en Yala Dev con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- **iPhone 14 (si lo usas, por DeviceMCP):** tiene la cuenta REAL de Jürgen con TestFlight. No modifiques ni borres datos que ya existan. Todo dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre. Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Si está ocupado («el iPhone 14 está ocupado por …»), sigue con el simulador; no reintentes en bucle.
- El iPhone 18 Pro Max personal de Jürgen **no se usa nunca**.
- **Ningún despliegue** (CloudKit, Supabase, Worker, gateway): lo hace Dan. Si lo construido necesita un cambio de servidor o de esquema de CloudKit, déjalo escrito y listo (código, pruebas y una nota «Para Dan» en el ticket y en el cierre), sin desplegarlo, y haz que la app funcione sin él.
- Presupuesto de pruebas de interfaz: corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final. Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue. Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint. Ninguna espera de más de 3 min sin escribir avance.
- Si creas algún secreto en el Llavero, pásalo a 1Password antes de cerrar (no se espera ninguno).
- PREGUNTAR, NO SALTAR: si algo vital te bloquea, pregunta o deja checkpoint según el modo; no lo saltes ni lo des por supuesto. Lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar». **No inventes decisiones de producto**: lo que Jürgen ya eligió está arriba; lo demás, con la opción recomendada del artifact o del ticket.
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es. No toques nada fuera de la lista.
- Nada de Markdown como entregable para Jürgen: el cierre es un artifact visual.

## Cierre
- Un solo PR. Informe de cierre como **artifact visual de Claude**, en lenguaje de usuario, con el antes y el después (las capturas), lo que cambia para quien usa Yala, y el link al PR. Secciones **«Saltado o asumido sin preguntar»** y **«Decidido sin consultar»**, cada una con motivo o «Nada». Lista los datos `PRUEBA-…` si tocaste el iPhone 14, y lo que quede «Para Dan».
- Auto-merge al cerrar, sin esperar al CI. Comenta las cards con `tablero comentar` y muévelas según el cierre; la card de arriba pasa a «in qa» a nombre de Jürgen con el link del artifact del cierre.
- Termina con `/cerrar-total`.

## Paso 0 (decisiones resueltas por Frank, sin nadie delante)

1. **Dónde se decide si suena.** En `NotificationService.sendNotification`, el único sitio por el que pasan todos los avisos
   locales. Lleva un tipo de aviso 2.4 (`TipoAviso24`); los emisores dentro del `toca:` lo pasan explícito y los de fuera
   (presupuesto, presupuesto de grupo, deuda, captura, error del atajo, tarjeta) se reconocen por su enlace, su
   identificador o su `userInfo` (`ClasificadorAvisos24`). El presupuesto al 100 % se reconoce comparando el cuerpo con el
   formato de `budgets.alerts.message.100`: `BudgetAlertService` está fuera del `toca:`.
2. **Tres niveles → nivel de iOS.** Acción = `.active` (sonido); «vence hoy» y «vencido» = `.timeSensitive`; saber y
   registro = `.passive` (sin sonido, solo al Centro y a la Bandeja). `willPresent` respeta el nivel.
3. **Lo que no suena no se manda a la pantalla bloqueada**: se guarda en Bandeja › Avisos y entra al Centro de
   Notificaciones en silencio (`.passive`). No se descarta: así «Resumen del día» sigue llegando.
4. **Resumen de pagos del día (B = «se quita»)**: deja de programarse; «vence hoy» avisa pago por pago, que es lo que
   ya hacía cuando no había resumen.
5. **Pago automático**: el aviso «Netflix · S/ 44.90 listo para aprobar» sale cuando `processDuePayments` guarda el
   borrador (no dentro de `createDraft`, que corre antes del guardado). Si el borrador no está completo, el título es
   «… por revisar» y el aviso no trae «Aprobar». El «hoy toca pagar» de ese mismo borrador ya no se repite.
6. **Silencio 22:00–7:00 de fábrica, editable.** Un aviso que nace dentro del silencio se programa para el final del
   silencio, en `.passive`; uno programado (tarjeta, recordatorios) que caería dentro se corre al final. Push de Grupos
   de noche: lo baja a `.passive` la extensión `YalaNotificacionSinDuplicar` leyendo el horario del App Group, con
   `mutable-content` en el payload del servidor (cambio escrito y probado en `gateway/src/groups/`, **sin desplegar**).
7. **Ajustes nuevos fuera del modelo sincronizado**: interruptor general, silencio y los interruptores que no tenían
   dueño viven en el App Group (`Avisos24Ajustes`). Los que ya tenían (pagos, grupos, presupuesto, deudas) escriben a
   través del suyo. `NotificationItem` no gana campos (sería esquema de CloudKit).
8. **Migración**: quien actualiza conserva lo que tenía encendido; instalaciones nuevas nacen con grupos y deudas
   encendidos (para que suenen los 8 del día de ejemplo). Los informes y recordatorios encendidos siguen llegando, sin
   sonar, y se ven en Bandeja › Avisos.
9. **Bandeja › Avisos** guarda en un JSON del App Group (lo escribe también la extensión), no en SwiftData.
10. **«Si hoy no anotaste nada»** usa el recordatorio de fin de día existente a las 21:00; si al reprogramar (cada vuelta
    a primer plano) ya hay un registro hoy, el de hoy se salta.
