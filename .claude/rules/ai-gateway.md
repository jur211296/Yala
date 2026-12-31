---
description: El proxy de IA del gateway y su contrato con la app — tareas, tabla de modelos, cupo de prueba, tamaño de la foto y banco. Se carga al tocar el enrutado de IA, la cuota, el banco o los clientes de IA de la app.
paths:
  - "gateway/src/ai/**"
  - "gateway/src/policy.ts"
  - "gateway/src/rate_limiter.ts"
  - "gateway/src/ratelimit.ts"
  - "gateway/bench/**"
  - "Yala/App/Services/ProxyClientFactory.swift"
  - "Yala/App/Services/ProxyErrorMapper.swift"
  - "Yala/App/Services/PlanGratis/**"
  - "Yala/App/Services/ImageVision/**"
  - "Yala/Services/VoiceTranscriptionService.swift"
  - "Yala/Services/TranscriptionParserService.swift"
  - "Yala/Services/AIPromptLanguage.swift"
  - "Yala/Services/InsightsLLMService.swift"
  - "Yala/Services/TrendsAIService.swift"
  - "Yala/Services/StatsAIAutoRefreshStore.swift"
  - "Yala/App/Logic/StatsAIAutoRefreshLogic.swift"
  - "Yala/App/ViewModels/InsightsViewModel.swift"
  - "Yala/App/ViewModels/TrendsAIViewModel.swift"
  - "Yala/Services/AntExpensesAIService.swift"
  - "Yala/App/Logic/AntExpensesAILogic.swift"
  - "Yala/App/Services/ReceiptSplitService.swift"
  - "Yala/Services/ChatAssistantService.swift"
  - "Yala/Services/Chat/**"
  - "qa/ai-bank/**"
  - "gateway/scripts/yala-ia-bank.ts"
---

# Proxy de IA: el gateway decide, la app dice qué pide (2026-10-07)

Decisión de Jürgen del 2026-10-07: el gateway elige proveedor, modelo y parámetros de cada llamada de IA, **primero por
calidad medida y después por precio**. La app ya no decide nada: dice qué tarea pide.

## Modo nube: la IA lee todo lo que haga falta (Jürgen, 2026-11-06)

**Regla de producto para TODA función de IA, las que ya existen y las que vengan.** Con la cuenta en la nube
(`CloudSyncFlags.storageMode == .cloud`), la IA puede leer todos los datos de la persona que hagan falta para contestar
con precisión y detalle: es la ventaja de la nube. En privado (iCloud) sigue valiendo lo mínimo de cada función y lo que
dice su permiso. Cinco cosas que no se tocan sin reabrirlo con Jürgen:

- **Los permisos lo dicen, en los 16 idiomas y de forma general**: la frase «Con tu cuenta en la nube, la IA puede leer
  además todos tus datos que hagan falta para ser precisa y detallada» está en el permiso de voz y foto
  (`aiConsent.processingMessage`), en el de Yala IA (`aiConsent.chatMessage`), en el pie de Ajustes › Privacidad de IA
  (`aiPrivacy.footerHint`) y en la descripción de privacidad de Perfil (`profile.privacyDesc`). El de Estadísticas
  (`aiConsent.insightsMessage`) lo dice con su ejemplo, y el de Yala IA en la nube (`aiConsent.cloudExploreMessage`) ya lo
  decía. Un permiso nuevo de IA lleva la frase.
- **Quedarse corto de contexto en la nube por privacidad es un bug, no una protección.** Una función nueva decide qué
  envía en los dos modos: el privado, mínimo; el de la nube, lo que haga falta para leer con precisión (notas, fechas,
  importes sueltos, más meses). Molde: `AntExpensesAILogic.payload(detailed:)` y el `isCloudProvider` de
  `InsightsViewModel`. Lo que se añade sigue pasando por la tarea del gateway y su tope de cuerpo (`maxBodyBytes`).
- **Lo que ya existía, alineado el mismo día:** el resumen de Estadísticas manda en la nube la nota del gasto más alto
  si el permiso se aceptó con el texto vigente (en privado, nunca: card `ve42`); los gastos hormiga Pro mandan en la nube grafías, subcategoría y cada compra con su
  fecha. Yala IA en la nube tiene su camino ampliado (`chat.explore`, abajo), que ya lee movimientos de cualquier fecha
  con su nota; está encendido al 100 % desde el 2026-11-22. Voz y foto leen la entrada de la persona y no necesitan más.
- **El aviso P1 de abajo («todo dato nuevo del contexto cabe en el aviso») es la regla del modo PRIVADO.** En la nube un
  tipo nuevo ya está decidido; lo que sigue siendo decisión de Jürgen es un PROVEEDOR nuevo (la política va primero).
- **La regla vale para leer, no para guardar**: nada de lo que viaja se guarda en el gateway ni en los logs (las claves
  del registro de uso las fija su test), igual que en privado.

**El permiso de Estadísticas tiene versión desde el 2026-11-06** (`AIConsentRevision.insights`, clave
`aiInsightsConsentVersion`; decisión A de Jürgen). Quien aceptó el texto anterior (versión 0) sigue con el resumen de
siempre, y lo NUEVO que el texto añade —hoy, los gastos hormiga con IA— le pide el permiso otra vez con un botón en vez
de salir solo (`InsightsViewModel.hasCurrentConsentProvider`, `AppPreferences.hasCurrentAIInsightsConsent`). **Una
función nueva que mande algo que el texto anterior no decía sube la versión de su permiso y mira la vigente**; lo que ya
salía sigue con el `Bool`. **El de voz y foto tiene versión desde el 2026-11-21** (`AIConsentRevision.processing = 1`,
clave `aiDataConsentVersion`; decisión 1 de Jürgen): el texto dice que con la foto viajan también los nombres de las
cuentas y las reglas de captura, nunca saldos ni números. Quien aceptó el anterior sigue con la foto de siempre (sin
nombres en iCloud privado) y la hoja de la foto le vuelve a pedir el permiso UNA vez (`CuentaSolaReglasHoja`,
`aiDataConsentAskedVersion`; «Ahora no» cuenta). Los demás permisos de IA no tienen versión todavía.
**Y `AIConsentRevision.receiptNames = 2` es el mismo permiso con una frase más (YAL-908, 31-dic-2026)**: al dividir una boleta
viajan los nombres de las personas. Aceptar escribe 2, pero lo de siempre (voz, foto, Bandeja con IA, Apple Pay) sigue
mirando `processing = 1`: subirlo lo apagaría a quien no volviera a aceptar. Solo los nombres de la boleta miran el 2
(`ReceiptNamesConsent`). ⇒ algo nuevo que añada una frase a ese texto usa su propia constante, no sube `processing`.

## El contrato de la tarea

- **`ProxyTask.rawValue` (app) = clave de `TASKS` (`gateway/src/ai/tasks.ts`).** Cambiar un nombre en un lado rompe el
  enrutado del otro. Lo fijan `ProxyTaskHeaderTests.taskNamesMatchTheGateway` (lee el TS) y `everyCallSiteNamesItsTask`.
- **Con `X-Yala-Task`, el cubo de cuota sale de la tarea**, no de `X-Yala-Category`. La app sigue mandando la categoría
  (derivada de la tarea) para los gateways de antes; si no casa, el gateway da 400. Sin cabecera (versiones instaladas),
  la tarea se deduce y el cubo es el declarado, como siempre.
- **`insights.hero` y `legacy.passthrough` son `deducedOnly`**: solo existen para versiones viejas y no se aceptan por
  cabecera. Una tarea nueva de la app entra en `TASKS`, en `ProxyTask` y en su fila de `ROUTES` el mismo día.

## La tabla (`gateway/src/ai/routes.ts`)

- **Cambiar el modelo de una tarea = editar su fila + `npm test` + desplegar el Worker.** Ninguna release. La fila sale
  del banco y su comentario dice con qué números.
- **Sin cabecera solo sirve OpenAI**: las versiones instaladas dicen en sus permisos que el contenido «se envía a
  OpenAI». Una fila de otro proveedor necesita su `LEGACY_OVERRIDES` de OpenAI, o `routeFor` lanza (test en
  `ai.routing.test.ts`). Encender otro proveedor exige además los textos de permisos y consentimiento en los 16 idiomas,
  la política de privacidad web publicada (producción de la web sigue a la rama 1.0), DPA y clave como secret.
  **La política va primero, y lo vigila un test** (2026-10-25, card `buer`): `gateway/test/ai.policy-providers.test.ts`
  exige que cada proveedor de una fila activa (`ROUTES` + `LEGACY_OVERRIDES`) salga en `privacyProvidersText` de los seis
  idiomas de la web. Encender Gemini sin tocar la política lo pone rojo en el job `gateway` del CI. El orden: política
  en `Web/` (es de Lola) → publicada en 1.0 → fila a `ROUTES`. Su control negativo se retira el día que la política
  nombre a Gemini.
- **Las filas `managed` ignoran los parámetros del cuerpo** (modelo, temperatura, formato): manda la fila. Un
  `maxOutputTokens` demasiado bajo trunca el JSON y la app lo rechaza: se fija con el p99 del banco ×2.
- **Toda fila de chat lleva tope de salida, también las preparadas y las de `LEGACY_OVERRIDES`** (2026-11-04,
  `test/ai.caps-and-usage.test.ts`). Las passthrough salen byte a byte con UN cambio: si la app no fijó tope, el
  gateway antepone `"max_completion_tokens":4096,` tras la `{` (`withPassthroughCap`). La transcripción no tiene
  tope de salida en la API de audio.
- **Cada llamada deja su registro de uso** (`src/ai/usage.ts`): tarea, categoría, proveedor, modelo, estado,
  `finish_reason`, tokens de entrada/caché/salida/razonamiento, ms e intentos. Nada del contenido ni del dispositivo:
  un campo nuevo pasa por el test que lista las claves. Un adaptador nuevo devuelve `finishReason` en su resultado.

## El cupo de prueba del plan free

- **5 notas de voz y 5 fotos EN TOTAL por CUENTA** (Jürgen, 2026-12-29: la misma regla en el iPhone y en la web). `policy.ts`
  lo declara con `trial`, el Durable Object lo cuenta sin ventana (`rate_limiter.ts`) y `ai/cuotaDeCuenta.ts` elige el cubo:
  `sub:<cuenta>` si la app manda la sesión en `X-Yala-User-Token` (`CupoGratis.cabeceras`, solo con los datos en la nube y en
  `photo.read`, `voice.transcribe` y `text.parse`); si no, el de la instalación, como antes. Transcribir y leer van al mismo cubo.
- **La app no tiene candado hasta que el gateway dice que se acabó** (`FeatureGateService.canAccess` + `CupoGratis`). Una
  puerta Pro nueva de voz o foto pasa por `canAccess`, no por `isProUser`.
- **El 403 `yala_trial_exhausted` dice en `param` qué cubo se acabó** (`account` o `device`). Con cuenta, la app solo guarda «se
  acabó» si es el de la cuenta: con la sesión sin poder leerse el gateway cuenta en el teléfono, y guardarlo cerraría para
  siempre una prueba que la persona no usó.
- **Leer un estado de cuenta sin Pro no gasta fotos de prueba:** va al cupo diario `statement` (`freeQuota` de la tarea). Cuántas
  conciliaciones caben lo dice la gratis del mes: una, la misma en la web (`shared-core/src/logic/conciliacionGratis.ts`, tabla
  `conciliador_web_uso`), y la app la consulta y la gasta en `POST /account/conciliacion`. Con los datos en iCloud cuenta el teléfono.
- **Una nota = un uso**: transcribir abre la nota (`notePairing: "grant"`) y leerla en los 10 minutos siguientes no gasta
  ni ocupa hueco de ráfaga (`"consume"`). Funciona igual para las versiones instaladas, que no mandan ninguna marca.
- **Un fallo del proveedor (5xx, 429, 408, red) devuelve el uso** (`refundQuota`). Un 4xx del proveedor sí gasta.
- **Agotado: 403 `yala_trial_exhausted`**, que la app enseña como «Ya usaste tus notas/fotos de prueba» con «Ver Yala Pro»
  (`ProxyErrorMapper.isTrialExhausted`). El copy no lleva la cifra a propósito: si el cupo cambia, no caduca.
- **Repartir un recibo en Grupos NO vive de este cupo (Jürgen, 2026-11-14: «Grupos es el gancho»).** Cubo propio
  `receipt`, DIARIO en los dos planes: Free 5 recibos al día, Pro 50, foto o voz con un solo contador. Las tres tareas
  (`receipt.photo`, `receipt.voice` y `receipt.transcribe`, que transcribe la nota del recibo para no abrir una nota de
  voz de personal) cuentan ahí; agotado es 429 `yala_quota_daily`, y la app ofrece Pro solo a Free. Sin candado en la
  app. Una IA nueva dentro de Grupos parte de esta regla, no de «Pro como personal». Lo fija
  `gateway/test/ai.receipt-split.test.ts`.
- **Staging corre `observe` y no bloquea**: el 403 solo se ve en producción. Se verifica con un token de 15 min para un
  dispositivo ficticio y `gateway/scripts/verify-ai.ts --trial`, a ritmo de persona (la ráfaga free es 5/min).
- **La prueba de cortesía de Yala IA de Primeros pasos (Y23-09, 2026-11-12) vive de este cupo, no del chat.** El plan
  Free no tiene cubo `chat` ni `suggestions`; dentro del tutorial el chat envía con `forceIntent: .register`
  (`ChatSheetView.courtesyTrial`), y «apuntar» solo llama a `text.parse` (cubo `voice`). ⇒ **un cambio que haga pasar
  «apuntar» por una tarea de `chat` o `suggestions`** (clasificar antes, sugerencias en el saludo) **rompe la prueba en
  producción con un 403**, y en staging no se ve (`observe`). Las sugerencias del saludo piden `chat.suggestions`, que en
  Free da 403: sin medir qué enseña el saludo entonces (pendiente del guion de iPhone del ticket
  `onboarding-2-3-learn-to-record-courtesy-trial`).

## La foto

- **La app reduce la foto al `maxEdge` de la fila `photo.read`**, que el gateway publica en `/config` (`ai.photoMaxEdge`).
  Sin él, 1536 (`PhotoUploadSizing`). Nunca se amplía. Cambiar el modelo de la foto puede cambiar ese número sin release.
- **El tipo de comercio (`merchantKind`, 2026-11-22, decisión 75) es una palabra de una lista cerrada, y la categoría la
  elige el teléfono.** La lista es `VisionMerchantKind` y también el `enum` de `PHOTO_SCHEMA`: `ai.photo-comercio.test.ts`
  lee el Swift y exige el mismo orden; un tipo nuevo va en los dos. El prompt la recibe ya calculada (`\(merchantKinds)`),
  porque el banco solo interpola identificadores sueltos. **Ninguna categoría del usuario viaja**: por eso vale en iCloud
  y en la nube sin tocar el permiso. Orden en `VisionDraftFactory`: memoria de comercios › lista común de comercios
  (desde el 2026-11-22, dentro de `MerchantMemoryService.suggest`) › IA › banco de comercios del teléfono (solo sus
  categorías sin duda, `VisionMerchantKind.fromCatalog`). Medir el acierto con el modelo real pide la clave de OpenAI del
  banco, que la Max no tiene.
- **«Comercios en común» (2026-11-22) comparte esta misma lista cerrada, y la lista común solo PROPONE.** El teléfono
  aporta `{comercio limpio, tipo}` (nunca la categoría, el importe ni la fecha) y la lista vive en D1 del gateway
  (`gateway/src/comercios-comun/`, que valida el tipo contra `PHOTO_MERCHANT_KINDS` sin `rent` ni `taxes`). Tres cosas
  que no se tocan sin reabrirlo con Jürgen: (1) la lista común devuelve `.suggest`, nunca `.autoAssign`, y una memoria
  del comercio aunque sea de una vez le gana; (2) solo aporta un borrador capturado (`ComerciosEnComunTipo.sourceContributes`)
  cuya subcategoría se traduce a UN tipo, y una aprobación nueva que llame a `updateMemory` pasa `source:` o no aporta
  (lo cuenta `ComerciosEnComunCableadoTests`); (3) la limpieza del nombre es UNA función para aportar y para buscar
  (`ComerciosEnComunNombre.clean`): con dos, un comercio aportado no se encontraría.
- **El «$» a secas lo decide la divisa principal del usuario** (`VisionCurrencyContext.dollarAlone`): si no se escribe con
  «$», es `null` y se elige en la revisión. El prompt enseña ¥ (JPY o CNY según el texto), R$, zł y CHF.

## La página de un estado de cuenta (`statement.read`, 2.4, 2026-12-22)

- **Texto digital primero, imagen si está escaneada**, desde `EstadoDeCuentaLector` (conciliador y «Empieza con tu último
  mes»). La hoja de la foto sigue mandando cada página de PDF como imagen a `photo.read`.
- **El texto sale de `PDFPageImport.columnText`, nunca de `PDFPage.string` a secas**: ese junta las columnas con un espacio,
  y un cargo y un abono salen iguales; si el banco dibuja por columnas, separa cada importe de su fila.
- **Sin imagen, el gateway exige el prompt del extractor** (`FINGERPRINTS["photo.read"]`) y 256 KB como mucho: es lo que
  impide chatear con el cubo de visión. Si cambia la primera frase de `systemPrompt(currency:)`, cambia la huella.
- **La espera de 90 s es solo de esta tarea** (`ImageVisionService.statementTimeout`) y su fila lleva un reintento. Subir el
  modelo o el esfuerzo de `photo.read` no arrastra a esta fila: la prueba que las compara se pone roja a propósito.
- **La tabla aparte de compras en cuotas va en `installments`, nunca en `transactions`** (YAL-715, 2026-12-23): el monto original
  no es un gasto del mes. Las reglas van en el mensaje de la página (`ImageVisionService.installmentRules`), en texto y en
  imagen, no en el de sistema, que es también el de la foto. El campo no es obligatorio: sin él, la página se lee como antes.
  Un campo nuevo va en `VisionInstallment` y en `STATEMENT_INSTALLMENT_FIELDS`, en el mismo orden (lo compara un test).
- **La fila de la tabla no trae la fecha del cobro, sino la de la compra.** Entra con el último día del período
  (`ConciliadorTarjeta.diaDeLasCuotas`); compararla por su fecha la dejaría fuera del mes.

## Casar cobros del banco con registros (`statement.match`, 2.4, 2026-12-23)

- **Solo viaja lo que sobró** de comparar y tiene al otro lado una pareja posible (`ConciliadorIA.paraLaIA`,
  `sobrantes`). Lo que ya cuadró, los saldos y la cuenta no viajan nunca.
- **La IA propone, la app pone las reglas y la persona decide.** Un par nuevo pasa por `ConciliadorMotor.sePuedePreguntar`, y
  la frase del motivo la escribe la app (16 idiomas): la IA elige de `STATEMENT_MATCH_REASONS`.
- **En iCloud privado hace falta el permiso propio del conciliador** (`ConciliadorIAServicio.permiso`), porque el de voz y foto
  no dice que viajen registros. No se resuelve subiendo `AIConsentRevision.processing`: apagaría la Bandeja con IA a quien
  no lo volviera a aceptar. Retirar el permiso general retira también este.
- **Cubo `inbox`, no `vision`**: en Free, `vision` son 5 fotos de prueba en total. Sin el interruptor `BANDEJA_IA`.
- **Los pares llegan antes de enseñar la lista** (12 s como mucho): después moverían las filas bajo el dedo.
- **Callar un par cuesta más que preguntar de más**: el gasto se duplica. Con «ante la duda, no lo propongas» la IA perdía
  10 de 60 pares y no inventaba ninguno; con «tú propones y la persona confirma», 2 de 96 y tampoco. Cambiar el prompt o el
  modelo se mide con `npm run bench -- --task statement.match` (32 casos inventados).

## La lectura de una frase (`text.parse`, 2026-10-09)

- **El formato lo decide la fila, no la app.** La app manda `json_schema` estricto (`TextParseResponseSchema`), pero la
  fila `managed` lo ignora: el JSON estricto vive en `ROUTES["text.parse"]` (`json_object` + `TEXT_PARSE_SCHEMA` +
  `strictSchema`), y por eso alcanza también a las versiones instaladas. Si cambias un campo del DTO, cambia los dos
  esquemas: `TranscriptionParserCurrencyTests.schemaMatchesTheGateway` compara sus `required`.
- **Los nombres de divisa compartidos se resuelven en Swift** (`ParserCurrencyContext`: principal → la única cuenta de
  la familia → el defecto) y el prompt recibe el código ya decidido. Las familias y las palabras clave de los ejemplos
  van UNA POR LÍNEA porque el banco las lee del Swift con una regex (`bench/lib/textParse.ts`).
- **Un ejemplo del prompt solo enseña una subcategoría de la lista del usuario** (o `null`): un nombre fijo enseña a
  inventar. Y la fecha tiene una sola regla: siempre `YYYY-MM-DD`, hoy si no la dijo.

## El medio de pago de una frase (`paymentHint`, card v466, 2026-11-04)

- **El modelo solo COPIA las palabras; la cuenta la elige Swift** (`PaymentMethodAccountLogic`, contra las cuentas del
  usuario). El prompt de la FRASE no lleva los nombres de las cuentas. La foto sí, desde el 2026-11-20: sección siguiente.
- **La palabra solo vale si está escrita en la frase**: es la red contra la invención, y la replica el banco
  (`acceptedPaymentHint`). Una mención que casa con dos cuentas no elige ninguna.
- **«El campo no vino» no es «el modelo dijo null»** (`paymentHintAnswered`): sin el campo (gateway sin desplegar, Siri en el
  dispositivo) la app busca una palabra del léxico en la frase, solo con un movimiento. Con el campo, manda el modelo.
- Lo usan las tres capturas que leen una frase: chat, nota de voz y Siri. Una cuarta que llame a `parseMultiple` pasa la
  frase a `PaymentMethodAccountLogic.mention`, o el mismo dictado elige cuenta en un sitio y no en otro.

## La cuenta sola al leer una foto (`payment` y `account`, 2026-11-20, decisión A + B de Jürgen)

- **Decide primero el teléfono** con la escalera común (`CuentaSolaAlLeer`: últimos 4, nombre entero, palabras, clase,
  moneda), que usan foto, Apple Pay, avisos del banco, correo, voz, Siri y chat, con las reglas del usuario delante (paso
  1, `CuentaSolaAlLeerReglas`). **La IA es la segunda capa, en la foto y en el chat**: en la foto, con la cuenta en la nube (`CloudSyncFlags.storageMode == .cloud`) la petición lleva los NOMBRES de las cuentas
  con su clase y su moneda (`CuentaSolaAlLeerPeticion`), y la IA devuelve `account`. **Nunca saldos, números de cuenta ni
  últimos 4**: el tipo no tiene sitio para ellos y lo fija `CuentaSolaAlLeerPeticionTests` sobre el cuerpo JSON.
- **En iCloud privado viajan con el permiso vigente** (decisión 1 de Jürgen, 2026-11-21): nombres y reglas solo si el
  permiso de voz y foto se aceptó en su versión 1 (`CuentaSolaAlLeerPeticion.Envio.foto`); con la anterior, nada nuevo.
- **La cuenta de la IA vale solo si existe y una palabra de su nombre está escrita en `payment`**
  (`CuentaSolaAlLeer.cuentaDeIA`). Coinciden → sola con «✦»; solo la IA → «sugerida»; discrepan → no elige y el selector
  enseña las dos con su motivo (`CuentaSolaAlLeer.combinar`).
- **`photo.read` va con `json_object` en OpenAI**: el esquema (`PHOTO_SCHEMA`, con los dos campos) solo lo imponen
  Anthropic y Gemini. La app tolera que no vengan o que no sean texto (`VisionTransaction`). El ejemplo del prompt los deja
  en `null`: uno con valor enseña a inventar.
- **El chat manda nombres siempre y reglas solo en la nube** (parte 2, 2026-11-21): el permiso de Yala IA ya promete los
  nombres de las cuentas; las reglas no, y por eso en privado no viajan (`Envio.chat`). La lista va al final del prompt de
  `text.parse` y la IA devuelve `account` (campo nuevo del esquema, en `TEXT_PARSE_SCHEMA` y `TextParseResponseSchema`,
  obligatorio y nullable). Voz y Siri no mandan lista y reciben `null`; las versiones instaladas lo ignoran.
- **Las reglas del usuario mandan sobre la IA** (`CuentaSolaAlLeer.combinar`): una regla cumplida elige sola aunque la IA
  diga otra cuenta, y un choque de reglas no lo deshace la IA. Viajan como texto en el mismo bloque
  (`CuentaSolaAlLeerPeticion.reglaTexto`: `text contains "zip"`, `merchant is "Uber"`, `Apple Pay card "…"`).

## El idioma de la respuesta (2026-10-07)

- **El idioma lo da `AIPromptLanguage.current` (de `AppLocale`), nunca `Locale.current`**, que es la región de formato:
  con la app en inglés y el iPhone en Perú decía español. Toda llamada que escriba texto que el usuario lee lo pide.
- **En el prompt va con nombre y código** (`AIPromptLanguage.label`: «italiano (it)»). El código solo dentro de una frase
  en español se lee como palabra («Responde en it», «en de») y el banco sacó un caso en español.
- **Las reglas no citan vocabulario español entre comillas** («Usa "gasto"»): el modelo lo copiaba tal cual en otros
  idiomas («Coffee gasto was…»). Medido en `gateway/bench/results/2026-10-07-idioma/REPORT-idioma.md`.
- **Una caché de texto generado lleva el idioma en la clave**, o cambiar de idioma devuelve el texto viejo.

## El banco (`gateway/bench/`)

- **La clave de OpenAI del banco cobra del mismo saldo prepago que producción** (organización de Yala, proyecto
  AI-bench). Un banco sin tope puede dejar a producción sin crédito: pon tope de gasto por corrida.
- **Los prompts se leen del Swift**: si cambias la firma de la función que los contiene (p. ej.
  `systemPrompt(currency:)`), cambia el marcador en `bench/lib/appRequests.ts`.
- **La latencia se mide en serie y sola** (candado `bench/.latency-lock`); en paralelo sale inflada.
- **La nota de la foto se mide con la limpieza REAL de la app** (2026-10-10): `bench/lib/noteCleaner.ts` compila
  `Yala/App/Logic/VisionNoteCleaner.swift` con `swiftc` y le pasa `[merchant, note]`. Si cambias la firma de
  `note(merchant:note:)`, cambia su `MAIN`. Los tests y el CI (Ubuntu) llaman a `gradePhoto` sin limpieza y miden solo
  la nota cruda. **Un cambio del prompt de la foto se juzga también por el acierto, no solo por la nota**: el 2026-10-10
  un prompt que pedía «nunca dejes vacíos comercio y nota» inventó movimientos en una página de resumen
  (`results/2026-10-10-nota-despues-v2/REPORT-nota.md`).

## Yala IA en la nube: el camino ampliado (`chat.explore`, 2026-10-18)

En modo nube, con el flag encendido, el modelo pide datos con herramientas que el gateway ejecuta contra las tablas del
usuario (`gateway/src/ai/explore/`). Diseño y decisiones pendientes: `docs/ai-cloud-vs-private-2026-10.md`.

- **En privado no se toca nada.** `YalaIAChatRouting.resolve` devuelve `.standard` sin leer el flag ni pedir el token, y
  la petición sale como `chat.answer` byte a byte. Lo fijan `YalaIAChatRoutingTests` y
  `ProxyTaskHeaderTests#standardRouteLeavesAsBefore`. Una lectura nueva en ese camino rompe la promesa del encargo.
- **Un solo flag, `AI_CLOUD_EXPLORE_ROLLOUT_PERCENT`, a `"100"` en staging y en producción desde el 2026-11-22**
  (`config.test.ts` se pone rojo si cambia). Volver a `"0"` es el apagado de emergencia; mover el porcentaje es de
  Jürgen. El texto de consentimiento de la nube (card `tablero-yala-ia-en-la-nube-el-texto-de-consentim-pi5z`) cubre
  notas y cualquier fecha, y desde el 2026-11-06 todos los permisos dicen la regla «Modo nube».
- **En la app falla cerrado en todos los builds.** `CloudRemoteFlags.aiCloudExploreEnabled` no pasa por `decide()`, cuyo
  `absentDefault` es `true` en DEV. No lo «unifiques» con los otros tres.
- **Con el flag a 0 o sin JWT válido, `chat.explore` se contesta como `chat.answer`**, sin herramientas: nunca un error
  nuevo. La fila de `chat.explore` es la de `chat.answer` (test): si cambias el modelo de una, cambia la otra.
- **Las herramientas son las del conector MCP**: `mcp/src/toolCore.ts` y lo que importa no pueden depender de ningún
  paquete (el CI del gateway no instala los del conector; lo fija `ai.explore.test.ts`). Su esquema JSON vive en
  `explore/tools.ts` y tiene que casar con el `zod` del conector salvo dos diferencias declaradas (sin `zona_horaria`,
  `limite` hasta 50): `mcp/test/toolSchemas.test.ts`.
- **Lista cerrada propia**: solo `GET` a las nueve tablas de `EXPLORE_TABLES`, con el JWT del usuario y nunca
  `service_role`. Una herramienta que lea otra tabla necesita añadirla ahí, o lanza sin tocar la red.
- **Una pregunta = un uso de la cuota `chat`**, con topes por pregunta (`EXPLORE_LIMITS`). El log `ai_route` lleva
  rondas, nombres de herramientas, caracteres y tokens; nunca argumentos ni resultados (test).

## Yala IA: el contexto, el prompt y la ruta del chat (2026-10-20)

Revisión medida con un banco de 50 preguntas (`docs/ai/revision-ia-2-2.md`). Cinco cosas que no se tocan sin reabrirlo:

- **Los saldos del contexto salen del libro ENTERO, las estadísticas de 13 meses.** `build(modelContext:)` lee todos los
  movimientos y los pasa a `buildFromArrays(balanceLedger:)`; el saldo de cada cuenta va por `AccountBalanceCalculator` y
  el total por `LiveBalanceCalculator`, con `asOf: now`. Con la ventana, un saldo inicial viejo dejaba el saldo de Yala IA
  a la mitad del Panel. Lo fija `ChatContextLedgerAndHistoryTests` (mutante: rojo).
- **«Hoy» es el día entero** (`LiveBalanceCalculator.TodayCutoff`): los períodos en curso cierran al final de hoy y la
  elegibilidad no corta por instante. Foto y voz fechan a las 12:00.
- **En privado, todo dato nuevo del contexto cabe en el aviso P1** (en la nube manda la regla «Modo nube» de arriba) («un resumen de tus últimos 13 meses: saldos y nombres de
  cuentas, totales por categoría, comercios frecuentes, presupuestos, pagos recurrentes y tus gastos más grandes de este
  mes»): agregados de esos tipos y de esa ventana. Un tipo nuevo (notas, movimientos sueltos de otros meses, más de 13
  meses) cambia lo que sale del teléfono y es decisión de Jürgen. Y cada carácter del JSON se paga en cada pregunta:
  medir con el banco antes de añadir (de 8,2k a 12,8k tokens en esta revisión).
- **Lo que el modelo calcula mal, se le da calculado**: mes más caro, totales por año, «el mismo mes del año pasado»,
  lo que queda de los presupuestos. El banco midió que leyendo 12 filas se saltaba diciembre y que sumaba mal cuatro
  presupuestos. Un campo agregado lleva un nombre que no se confunda con el de un elemento
  (`all_budgets_remaining`, no `budgets_remaining`: con el segundo contestó «te quedan S/ 1.859 en Comidas fuera»).
- **`ChatIntentClassifierService.preRoute` solo da `ask`, y nunca con una cifra o un verbo de apuntar.** Ahorra
  `chat.intent` (~1,4 s) en las preguntas claras. `YalaIAQuestionRouteTests` lo pasa por las 115 frases del banco de
  `chat.intent`: un patrón nuevo que contradiga una etiqueta lo pone rojo.

**El banco se repite así**: `YalaIABankDumpTests` (apagado sin `TEST_RUNNER_YALA_AI_BANK_DIR`) vuelca las peticiones
reales sobre `realista`, y `gateway/scripts/yala-ia-bank.ts` las manda a staging con el token del bypass de desarrollo.
Baja el centinela de la semilla de categorías antes de sembrar: puesto, la semilla sale sin categorías y el banco mide
un libro sin gastos.

## Los textos con IA de Estadísticas salen solos (encargo `estadisticas-ia-automatica`, 2026-11-03)

Pro con la IA aceptada ve el resumen (Resumen, Distribución) y el análisis de Tendencias sin tocar nada. Lo que no se
toca sin reabrirlo:

- **Una sola decisión, `StatsAIAutoRefreshLogic.decide`**, para las dos páginas: ≥5 registros, mismas cifras = lo guardado
  (aunque tenga más de 24 h), antirrebote de 10 min por ranura (también para la primera), cambio relevante (±3 registros
  o un total ±10 %) y, sin él, una regeneración al día si lo guardado tiene 24 h. **Techo: 4 automáticas por página y
  día**; lo manual no cuenta. Un texto de IA nuevo en Estadísticas pasa por ella, o se dispara sin techo.
- **La ranura no lleva cifras** (período, filtros por nombre con `InsightsViewModel.aiFilterIdentity`, tono, enfoque,
  idioma, divisa): es lo que se enseña mientras se regenera. Nunca `hashValue` en una ranura o una huella: cambia en cada
  lanzamiento y cada arranque sería una primera vez pagada.
- **El intento se apunta al pedirlo** (`StatsAIAutoRefreshStore.recordGeneration`), no al recibirlo: un fallo también
  gasta y así el techo acota los reintentos. Sin red no se apunta ni se llama.
- **La petición automática va en una tarea propia**, fuera del `.task(id:)` que la decide: cambiar de pestaña recalcula,
  sube la versión y cancelaría una llamada ya pagada.
- **Un fallo automático es silencioso**: lo guardado se queda; sin nada, vuelve el botón de siempre (ni la tarjeta de
  error ni el aviso V2-06, que son de lo pedido a mano).
- **Coste medido** (banco del 2026-10-07): `insights.cards` 0,48 USD/1000 y `trends.summary` 4,49 USD/1000. Con el techo,
  como mucho ≈0,02 USD por usuario y día; lo normal, una de cada (≈0,005). Si cambia el modelo de una de las dos filas
  de `routes.ts`, rehaz la cuenta antes de tocar el techo.
- XCUITest: `-uitest-stats-ai-reply` contesta sin red con `StatsAIUITestReply`; la decisión sigue siendo la de producción.
  Sus claves (`StatsAIAutoRefreshStore.storageKeys`) las borran «Vaciar datos» y `-uitest-reset`.

## La lectura del correo del banco vive FUERA de `src/ai/` (encargo S2 de 2.3, 2026-11-04)

- **`gateway/src/mail/read.ts` lleva su propia fila (`MAIL_READ_ROUTE`, `gpt-6-luna`) y su propio tope** (entrada 6.000
  caracteres, salida 400 tokens): S1 tenía `src/ai/` cuando se escribió (opción B de Jürgen). **Reconciliado con S1 al
  rebasar el mismo día**: cada lectura deja su fila en `yala_ai_usage` con `recordUsage` (tarea `mail.read`, cubo
  `mail`), y el tope cumple la regla de S1 de que toda llamada de chat salga con `maxOutputTokens`.
- **No está en `TASKS`/`ROUTES`, a propósito**: esa tabla es también lo que la app puede pedir por el proxy con
  `X-Yala-Task`, y la lectura del correo solo la lanza el servidor. Si algún día entra, como `deducedOnly`, y el test
  de topes de S1 la cubrirá sola.
- **Usa el adaptador de OpenAI de siempre**: ningún proveedor nuevo, así que la política no cambia por proveedor. Si la
  fila pasa a otro, aplica el orden de arriba (política primero).
- **El cupo es por CUENTA, no por instalación**: 5 correos leídos sin Pro (`mail_addresses.trial_used`, D1); el correo
  llega sin dispositivo. Un 5xx/429/408/red del proveedor devuelve el uso y olvida el «visto» para que un reenvío lo
  reintente. El código de Gmail no pasa por la IA ni gasta, y no deja fila de uso.
- **El correo no se guarda nunca**: ni cuerpo, ni asunto, ni remitente; ni en D1, ni en los logs (`[mail] outcome=…`),
  ni en la fila de uso (test). Lo que la política promete (sección 6 y «Conservación» de la web) depende de esto.

## La capa de IA liviana de la Bandeja (`inbox.enrich`, 2.3.1, lote L10)

Lo que llega por Apple Pay, el aviso o el correo del banco pasa, tras guardarse, por una llamada corta
(`BandejaIAServicio` → `BandejaIALogica`): nombre limpio, subcategoría y cuenta de las listas de la persona y con qué
planificado cercano se junta. Cinco cosas que no se tocan sin reabrirlo con Jürgen:

- **Detrás del interruptor `BANDEJA_IA`** (`wrangler.toml`: `on` en staging, `off` en producción; `/config` →
  `ai.bandejaIA`; `BandejaIAInterruptor`, fail-closed). Encendida manda a la IA el cargo de Apple Pay o del aviso y los
  planificados cercanos (nombre, importe, fecha, nombre de la cuenta), que la política de privacidad aún no nombra: la
  enciende el lote Legal al publicarla. Apagada, la app no manda nada y el gateway contesta 403 `yala_feature_off` sin
  cuota ni modelo. `config.test.ts` se pone rojo si cambia el valor de producción.
- **Gratis para todos con cupo diario** (cubo `inbox`: Free 40, Pro 200; criterio de precios del 29-nov). No gasta la
  prueba de voz ni de foto. Encendida, sustituye a la sugerencia de Pro de Apple Pay (`ApplePayIASugerencia`), que queda
  como camino con la capa apagada.
- **La IA nunca une sola.** Su pareja se apunta en `BandejaIAParejas` (solo este teléfono; lo borra «Vaciar datos») y
  entra por `aiPairs` en `BandejaPlanificadoMatchLogic.questions`: sube a «se pregunta» el planificado que eligió y, para
  ese cargo, retira lo que solo casaba por nombre. Nunca a fuerte; un alias aprendido no lo toca. Es el punto de enganche
  del lote de emparejar (L09).
- **Solo rellena lo vacío**, con las reglas de `AvisoBancoIALogica` (confianza ≥ 0,5, marca «Sugerido»): la cuenta solo
  si una palabra de su nombre está en el medio de pago; la descripción solo si la persona no la tocó. El correo del banco
  limpia el nombre en su propia lectura (`merchant_name` de `mail/read.ts`, sin coste nuevo ni interruptor) y solo pide
  la capa si hay planificados cerca. La memoria de comercios del correo se busca con el limpio y, si no da nada, con el
  original (lo aprendido antes de 2.3.1).
- **El banco mide con los casos de `bench/cases/inbox.enrich.json`**, y su «antes» (`reglas`) lo fija
  `BandejaIABancoCasosTests` con la regla real. El mensaje de sistema se lee del Swift (`static let sistema = """`); el
  del usuario lo replica `bench/lib/bandejaIA.ts`: si cambias `BandejaIALogica.peticion`, cambia la réplica.
