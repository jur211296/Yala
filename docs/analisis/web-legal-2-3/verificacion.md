# Verificación: política y términos 2.3 en yala-app.pe (2-dic-2026)

Rama `encargo/2026-12-02-web-textos-legales-2-3`, nacida de `origin/1.0` en `8b768a7af9`. Fuente de los hechos: `origin/2.3`
en `98bc042e15`. Todo lo de abajo se **midió** sobre el build de esta rama salvo donde se dice otra cosa.

Cómo se reproduce: `cd Web && npm ci && npm run build`, y después el script de comprobación que generó las secciones 1-4
(lee `Web/dist`, `translations.ts` y los rótulos reales de la app 2.3 por idioma). La guarda del servidor:
`cd gateway && npm test -- test/ai.policy-providers.test.ts` → **3/3 en verde** con estos textos.

## 1. Build y páginas
- Páginas HTML en `dist`: base `origin/1.0` = **43**, esta rama = **43**.
- Desaparecen: ninguna. Nuevas: ninguna.
- Funciones del servidor (invitación): ['_render.func']

## 2. Claves de `translations.ts`
- Claves legales (`legalKeys`): **88**.
- `es`: 88/88 claves con texto, sin texto en otro idioma ni copiado del español.
- `en`: 88/88 claves con texto, sin texto en otro idioma ni copiado del español.
- `de`: 88/88 claves con texto, sin texto en otro idioma ni copiado del español.
- `fr`: 88/88 claves con texto, sin texto en otro idioma ni copiado del español.
- `it`: 88/88 claves con texto, sin texto en otro idioma ni copiado del español.
- `pt`: 88/88 claves con texto, sin texto en otro idioma ni copiado del español.
- `pt-pt`: 88/88 claves con texto, sin texto en otro idioma ni copiado del español.
- `nl`: 88/88 claves con texto, sin texto en otro idioma ni copiado del español.
- `pl`: 88/88 claves con texto, sin texto en otro idioma ni copiado del español.
- `ja`: 88/88 claves con texto, sin texto en otro idioma ni copiado del español.
- `zh-Hans`: 88/88 claves con texto, sin texto en otro idioma ni copiado del español.

## 3. Menciones nuevas y retiradas, por idioma (texto de las páginas construidas)
| Idioma | Página | Anthropic | Claude | OpenAI | xAI | Sentry | Cloudflare | «Tu IA» | Yape | 30 | 90 | Retirado (contador de prueba / «Perfil →») |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| es | privacy | 2 | 2 | 7 | 2 | 2 | 7 | 11 («Tu IA») | 2 | 8 | 12 | ✅ ninguno |
| es | terms | 1 | 1 | 2 | 1 | 0 | 0 | 7 («Tu IA») | 0 | 1 | 1 | ✅ ninguno |
| en | privacy | 2 | 2 | 7 | 2 | 2 | 7 | 11 («Your AI») | 2 | 8 | 12 | ✅ ninguno |
| en | terms | 1 | 1 | 2 | 1 | 0 | 0 | 7 («Your AI») | 0 | 1 | 1 | ✅ ninguno |
| de | privacy | 2 | 2 | 8 | 2 | 2 | 8 | 11 («Deine KI») | 2 | 8 | 12 | ✅ ninguno |
| de | terms | 1 | 1 | 2 | 1 | 0 | 0 | 7 («Deine KI») | 0 | 1 | 1 | ✅ ninguno |
| fr | privacy | 2 | 2 | 8 | 2 | 2 | 7 | 11 («Ton IA») | 2 | 8 | 12 | ✅ ninguno |
| fr | terms | 1 | 1 | 2 | 1 | 0 | 0 | 7 («Ton IA») | 0 | 1 | 1 | ✅ ninguno |
| it | privacy | 2 | 2 | 8 | 2 | 2 | 7 | 11 («La tua IA») | 2 | 8 | 12 | ✅ ninguno |
| it | terms | 1 | 1 | 2 | 1 | 0 | 0 | 7 («La tua IA») | 0 | 1 | 1 | ✅ ninguno |
| pt | privacy | 2 | 2 | 7 | 2 | 2 | 7 | 11 («Sua IA») | 2 | 8 | 12 | ✅ ninguno |
| pt | terms | 1 | 1 | 2 | 1 | 0 | 0 | 7 («Sua IA») | 0 | 1 | 1 | ✅ ninguno |
| pt-pt | privacy | 2 | 2 | 7 | 2 | 2 | 7 | 11 («A tua IA») | 2 | 8 | 12 | ✅ ninguno |
| pt-pt | terms | 1 | 1 | 2 | 1 | 0 | 0 | 7 («A tua IA») | 0 | 1 | 1 | ✅ ninguno |
| nl | privacy | 2 | 2 | 8 | 2 | 2 | 7 | 11 («Jouw AI») | 2 | 8 | 12 | ✅ ninguno |
| nl | terms | 1 | 1 | 2 | 1 | 0 | 0 | 7 («Jouw AI») | 0 | 1 | 1 | ✅ ninguno |
| pl | privacy | 2 | 2 | 8 | 2 | 2 | 7 | 11 («Twoja AI») | 2 | 8 | 12 | ✅ ninguno |
| pl | terms | 1 | 1 | 2 | 1 | 0 | 0 | 7 («Twoja AI») | 0 | 1 | 1 | ✅ ninguno |
| ja | privacy | 2 | 2 | 7 | 2 | 2 | 7 | 11 («あなたのAI») | 2 | 8 | 12 | ✅ ninguno |
| ja | terms | 1 | 1 | 2 | 1 | 0 | 0 | 7 («あなたのAI») | 0 | 1 | 1 | ✅ ninguno |
| zh-Hans | privacy | 2 | 2 | 7 | 2 | 2 | 7 | 12 («你的 AI») | 2 | 8 | 12 | ✅ ninguno |
| zh-Hans | terms | 1 | 1 | 2 | 1 | 0 | 0 | 7 («你的 AI») | 0 | 1 | 1 | ✅ ninguno |

## 4. Comprobaciones de forma
- `es`: ✅ enlace a la política, OpenAI en proveedores, sin Gemini, numeración 1-16 y 1-15, negritas cerradas
- `en`: ✅ enlace a la política, OpenAI en proveedores, sin Gemini, numeración 1-16 y 1-15, negritas cerradas
- `de`: ✅ enlace a la política, OpenAI en proveedores, sin Gemini, numeración 1-16 y 1-15, negritas cerradas
- `fr`: ✅ enlace a la política, OpenAI en proveedores, sin Gemini, numeración 1-16 y 1-15, negritas cerradas
- `it`: ✅ enlace a la política, OpenAI en proveedores, sin Gemini, numeración 1-16 y 1-15, negritas cerradas
- `pt`: ✅ enlace a la política, OpenAI en proveedores, sin Gemini, numeración 1-16 y 1-15, negritas cerradas
- `pt-pt`: ✅ enlace a la política, OpenAI en proveedores, sin Gemini, numeración 1-16 y 1-15, negritas cerradas
- `nl`: ✅ enlace a la política, OpenAI en proveedores, sin Gemini, numeración 1-16 y 1-15, negritas cerradas
- `pl`: ✅ enlace a la política, OpenAI en proveedores, sin Gemini, numeración 1-16 y 1-15, negritas cerradas
- `ja`: ✅ enlace a la política, OpenAI en proveedores, sin Gemini, numeración 1-16 y 1-15, negritas cerradas
- `zh-Hans`: ✅ enlace a la política, OpenAI en proveedores, sin Gemini, numeración 1-16 y 1-15, negritas cerradas

**Resultado de 1-4:** ✅ todo pasa.

## 5. Cada afirmación nueva, contrastada con el código de 2.3

Rutas relativas a la raíz del repo, leídas de `origin/2.3` en `98bc042e15` (2-dic-2026). Se citan las líneas que lo
prueban; la columna «Medido» dice si lo leí yo en el código (✅) o si sale de un informe de exploración que comprobé por
muestreo (🔎).

| Afirmación publicada (sección) | Dónde lo dice el código | Medido |
|---|---|---|
| El correo del banco necesita la cuenta en la nube (P2, P7, T3) | `gateway/src/mail/routes.ts:52` (JWT de Supabase + App Attest); `Yala/App/Views/Settings/BankEmailForwardingView.swift:21-23` | ✅ / 🔎 |
| Es gratis (P7, T10) | `gateway/src/mail/email.ts:35` «Gratis y sin cupo para todos desde el 2026-11-29»; `gateway/src/mail/routes.ts:37` | ✅ |
| Ya no hay contador de correos de prueba (se retira de P13) | `gateway/src/mail/store.ts:30-31` «Del cupo de prueba retirado el 2026-11-29… Ya no se escriben ni se leen» | ✅ |
| A OpenAI va el texto con asunto y remitente (P7) | `gateway/src/mail/mime.ts:71` `Asunto: ${mail.subject}\nDe: ${mail.from}\n\n${mail.text}`; modelo `gateway/src/mail/read.ts:64-66` (`openai`, `gpt-6-luna`) | ✅ |
| …junto con nombres de cuentas (tipo y divisa) y subcategorías, nunca saldos (P7) | `gateway/src/mail/read.ts:133-149` (`MailContext`: subcategorías y cuentas `name/kind/currency`) y `:173`; `gateway/src/mail/store.ts:286-294` | ✅ |
| Esa lista se guarda y caduca a los 90 días si no se renueva (P7, P13) | `gateway/src/mail/store.ts:243` `MAIL_CONTEXT_TTL_SECONDS = 90 * 24 * 3600`; `:249` `expirationTtl` | ✅ |
| No se guarda el correo, ni asunto ni remitente; el movimiento, 30 días o hasta que la app lo recoge (P7, P13) | `gateway/src/mail/email.ts:40`; `gateway/src/mail/store.ts:22` `DRAFT_TTL_MS = 30 días`; `store.ts:133-148` (`DraftPayload`); `store.ts:215-222` (`ackDrafts`) | ✅ / 🔎 |
| Notificación con importe y comercio, la entrega Apple (P7) | `gateway/src/mail/notify.ts:55-58` (`loc-args: [amount, merchant]`), `:140` (APNs) | ✅ |
| Huella de cada aviso, sin contenido, mientras haya cuenta (P7, P13) | `gateway/src/mail/email.ts:167-172` (SHA-256), `gateway/src/mail/store.ts:95-113`, borrado en `:225-238` | 🔎 |
| Gmail: solo código y enlace, enseñados 24 h; quedan hasta que llega otro o se elimina la cuenta (P7, P13) | `gateway/src/mail/store.ts:24` `GMAIL_CODE_TTL_MS = 24 h`, `:33-35` (`gmail_code`, `gmail_link`) | ✅ |
| Al eliminar la cuenta se borra lo del correo (P13, P14) | `gateway/src/mail/store.ts:225-238` (`deleteMailData`: borradores, huellas, dirección, lista y tokens) | ✅ |
| Yape y Plin por correo pasan por la misma lectura (P7) | `gateway/src/mail/read.ts:79`, `:95`, `:99` | ✅ |
| Avisos del banco con el atajo: se leen en el teléfono, sin servidor (P6) | `Yala/App/Intents/BankNoticeIntent.swift:114` (reglas), `Yala/App/Logic/AtajoBanco/BankNoticeModelReader.swift:5-6` (modelo del propio iPhone) | 🔎 |
| Capturas de constancias de Yape o Plin: van por la lectura de fotos, sin metadatos (P6) | `Yala/App/Logic/VisionNoteCleaner.swift:116` (limpia «yapeaste», «plin»…); `Yala/App/Services/ImageVision/ImageVisionService.swift:312-330` (JPEG «SIN metadatos») | ✅ |
| Dividir una boleta: la foto va a OpenAI por el servidor y no se guarda (P6) | `Yala/App/Services/ReceiptSplitService.swift:107-120` (tarea `.receiptPhoto`); `gateway/src/ai/routes.ts:289-299`; `Yala/App/Views/DividirBoleta/DividirBoletaModel.swift:4-5`, `:43` | ✅ / 🔎 |
| Leer una boleta es gratis con límite diario (T10) | `gateway/src/policy.ts:49` (`free.receipt.daily: 5`), `:41` (Pro: 50) | ✅ |
| Yala IA con la nube busca movimientos de cualquier fecha, máximo 50 por búsqueda, sin cambiar nada (P6) | `gateway/src/ai/explore/prompt.ts:12` «movimientos de cualquier fecha»; `gateway/src/ai/explore/tools.ts:26` `EXPLORE_MAX_MOVEMENTS = 50`; herramientas de solo lectura en `tools.ts:41-100`; encendido en producción `gateway/wrangler.toml:200` (`AI_CLOUD_EXPLORE_ROLLOUT_PERCENT = "100"` bajo `[env.production.vars]`, `:109`) | ✅ |
| Yala IA sigue usando el resumen de 13 meses (P6) | `Yala/Services/Chat/FullFinancialContextBuilder.swift:73` (`-13` meses) | ✅ |
| Todas las tareas activas de IA son de OpenAI; Gemini está preparado y apagado, y no se nombra (P6, P11) | `gateway/src/ai/routes.ts:406-412` (`PREPARED_ROUTES`, `gemini`); guarda `gateway/test/ai.policy-providers.test.ts` en verde con estos textos | ✅ |
| Yala IA es Pro; voz y foto, Pro con prueba de 5 (T10) | `Yala/App/Services/FeatureGateService.swift:21`, `:26-27` (4 cuentas, 3 presupuestos), `:35` | ✅ |
| Tu IA: Claude, ChatGPT o Grok (P8, T8) | `Yala/Resources/es.lproj/ConectaTuIA.strings:11` «Claude, ChatGPT o Grok»; `mcp/src/writeTool.ts:414-416` | ✅ / 🔎 |
| Tu IA lee cuentas y saldos, movimientos de cualquier fecha, categorías, etiquetas, presupuestos, recurrentes y la Bandeja (P8) | `mcp/src/pages.ts:138` (pantalla de permiso: «leer tus cuentas y sus saldos, tus movimientos, categorías y etiquetas…»), `:130` (Bandeja); `shared-core/src/toolCore.ts:423-452` (`buscar_movimientos` con `desde`/`hasta`) | ✅ |
| …incluida tu parte de gastos compartidos ya apuntada (P8) | `shared-core/src/toolCore.ts:512` `gasto_de_grupo: tx.split_expense_id !== null` | ✅ |
| Solo deja borradores que cuentan al confirmarlos; no cambia ni borra; no ve grupos (P8, T8) | `mcp/src/writeTool.ts:25-29`; `mcp/src/pages.ts:132-134` «No podrá cambiar ni borrar nada… Tampoco verá tus grupos»; `mcp/src/inboxTool.ts:12` | ✅ |
| Necesita la nube; es gratis (P8, T8, T10) | `mcp/src/authorize.ts:299-306` (`sin_nube`); `Yala/Resources/es.lproj/ConectaTuIA.strings:32` «Gratis.»; `Yala/App/Logic/ConectaTuIA/ConectaTuIALogic.swift:65-66` | ✅ |
| Vence a los 30 días sin uso y a los 90 como máximo; se desconecta desde la app (P8, P13, T8) | `mcp/src/tokens.ts:35-36` (`GRANT_IDLE_SECONDS = 30 días`, `GRANT_MAX_AGE_SECONDS = 90 días`); `mcp/src/connections.ts:5-6`; `ConectaTuIA.strings` «Desconectar… Deja de leer y de apuntar al momento» | ✅ |
| Borradores de Tu IA 30 días; huella 90 días; registro técnico sin datos financieros (P8, P13) | `gateway/src/connector/store.ts:25` (30 días), `:129` (`CONNECTOR_REF_TTL_MS = 90 días`); `mcp/src/audit.ts:1-12` | ✅ |
| Al eliminar la cuenta se borran los borradores de Tu IA (P14) | `gateway/src/connector/store.ts:441-445` + la cola común `mail_drafts` de `deleteMailData` | ✅ |
| Compartido: una persona es un grupo de dos; de ella solo se guarda el nombre escrito; no se leen contactos (P5, T6) | `Yala/App/Logic/Compartido/CompartidoPersonaAlta.swift:5-7`, `:22` (80 caracteres); sin uso de `Contacts`/`CNContact` en `Yala/` | ✅ / 🔎 |
| El enlace para una persona lleva el nombre con que se la apuntó y el de quien invita (P5) | `Yala/Services/Groups/InviteLinkService.swift:127-138` (`n`, `u`, `k=p`; «`n` lleva el nombre que le puso quien invita») | ✅ |
| Compartido es gratis (T10) | `Yala/App/Services/FeatureGateService.swift:13-21` (sin caso de Grupos); `gateway/src/groups/routes.ts:84` | 🔎 |
| Comercios en común (P6, P10, P13) | `Yala/Services/ComerciosEnComun/ComerciosEnComun.swift:79` («Aportar comercios»); `gateway/src/comercios-comun/` | ✅ (texto ya publicado en 2.3) |
| Yala en el navegador: sesión 30 días sin uso, 90 máx., equipo compartido 30 min; navegador y ciudad aproximada; Turnstile (P4, P13) | `webapp/src/worker/session.ts:18-20`, `:105-114`; `webapp/src/worker/app.ts:374-376` (`describeBrowser`, `approximateCity`); `webapp/README.md:37`, `:51` (Turnstile); `https://app.yala-app.pe/` responde 200 | ✅ |
| Lo apuntado en el navegador llega como borrador, 30 días (P4, P13) | `webapp/src/worker/drafts.ts:1-4`, `:23` | ✅ |
| Fotos de recibos y de perfil no suben; el logo de un pago planificado sí, a un almacenamiento privado (P4, P11) | `Yala/Utils/ProfileImageStorage.swift:5`; `Yala/Services/CloudSync/PagoLogoPropio/PagoLogoPropioSync.swift:6-7` (bucket privado `scheduled-payment-logos`); única subida a Storage en `Yala/` | ✅ |
| Sentry en la app y en el servidor, sin datos del usuario ni IP (P11, P12) | `Yala/Services/ErrorReporting/ErrorReportingService.swift:156-160`; `gateway/src/sentry.ts:74-75` (`infer_ip: "never"`) | ✅ |
| App Attest acompaña también al correo del banco (P10) | `gateway/src/mail/routes.ts:52` (`requireUserAndAttest`) | ✅ |

### Lo que `privacidad-2.3.md` pedía y **no** se publica tal cual

- **«Sin conexión bancaria»** no se quita: sigue siendo cierto (Yala no se conecta al banco ni pide claves). Se
  matiza: el correo del banco lee solo lo que la persona reenvía.
- **«Perfil →»** de los textos de 1.0 pasa a **«Ajustes →»**: en 2.3 la pantalla se llama «Ajustes»
  (`Yala/Resources/es.lproj/Localizable.strings`, `profile.title` y `settings.title` = «Ajustes»).
- **«Vaciar mis datos… conserva tu cuenta y tus grupos»**: se mantiene, nombrando Compartido.
- **«Desactivar el correo del banco»** no se promete: en 2.3 no encontré un botón que borre la dirección
  (`BankEmailForwardingView.swift` no tiene acción destructiva). La política dice lo que sí es cierto: deja de leerse
  lo que no se reenvía, y al eliminar la cuenta se borra todo.
- **Retención en OpenAI**: el código no la fija. Se mantiene la frase ya publicada («según la política de OpenAI para
  su API, no usa estos datos para entrenar sus modelos»), que habla de la política del proveedor, no de nuestro código.
- **El techo de 50 correos al día** (`gateway/src/mail/store.ts:21`) no se publica: es una defensa técnica, no un dato
  personal.

## 6. Coherencia entre política, términos y la etiqueta App Privacy

Etiqueta propuesta para 2.3 (`marketing/App Store/privacidad-2.3.md` de `origin/2.3`): Contenido del usuario con **Correos o
mensajes de texto**, Fotos, Audio y Otro, vinculado, para funcionalidad; Diagnóstico con Datos de fallos, Rendimiento y
Otros, no vinculado; sin rastreo; el resto sin cambio.

| Lo que declara la etiqueta | Dónde lo dice la política | Dónde lo dicen los términos |
|---|---|---|
| Correos o mensajes de texto, vinculado | P7 «Correo del banco»: qué se recibe, qué va a OpenAI, qué se guarda y cuánto | T3 (necesita la cuenta en la nube), T7 «Lecturas automáticas» |
| Fotos y Audio, vinculado | P6: voz, fotos, Dividir una boleta y capturas de Yape o Plin; no se guardan en el servidor | T7, T10 (voz y foto son Pro con prueba; leer una boleta es gratis con límite) |
| Datos de fallos y Rendimiento, no vinculado | P11 (Sentry) y P12: identificador aleatorio de la instalación, sin IP ni datos del usuario | — |
| Sin rastreo | P10 y P12: sin IDFA ni rastreo entre apps | — |
| Lo que la persona conecta con Tu IA **no** va en la etiqueta | P8 y P11: Anthropic, OpenAI y xAI tratan los datos por su cuenta, con sus condiciones, cuando la persona conecta su asistente | T8: la persona elige el asistente y responde de lo que este haga fuera de Yala |
| — (solo web) | P4: Yala en el navegador guarda el navegador y una ciudad aproximada para la lista de sesiones | — |

No hay contradicciones: lo que la etiqueta declara vinculado aparece en la política con su retención, y lo que la
política cuenta y la etiqueta no (los asistentes de Tu IA, la sesión del navegador) es justo lo que la propuesta deja
fuera a propósito: lo trata un tercero elegido por la persona, o no pasa por la app. Gratis y Pro dicen lo mismo en
P7, P8 y T10.

**Fuera de este encargo, pero encontrado:** el manifiesto de la app `Yala/Resources/PrivacyInfo.xcprivacy` en
`origin/2.3` sigue sin `EmailsOrTextMessages`, `CrashData` ni `PerformanceData` (medido el 2-dic). Es de la app, no de
la web; queda anotado para que lo cierre la versión.

## 7. Capturas (antes en producción, después en el build de esta rama)

`astro preview` no sirve con el adaptador de Vercel («The @astrojs/vercel adapter does not support the preview
command»). En su lugar se sirvió `Web/.vercel/output/static`, que es exactamente lo que Vercel publica, y se capturó a
390 px de ancho. Las páginas de privacidad pasan ahora de 16 000 px, el máximo de una captura de Chrome, así que se
capturaron en dos tramos unidos en el píxel 15 000; se revisó la costura.

En el repo, `docs/analisis/web-legal-2-3/capturas/`: `antes-` y `despues-` de privacidad y términos en es, en, ja y zh-Hans. Las 44
(los 11 idiomas) están en la carpeta de evidencias de la entrega.

## 8. Lo que no se cambió a propósito

- `Web/src/i18n/translations.ts` fuera de las claves legales: ni portada ni soporte.
- La pregunta de la portada «¿Necesito conectar mi banco?» sigue siendo cierta (Yala no se conecta al banco) y no se tocó.
- Por qué no se trae el resto de la web de 2.3: `traer-de-2-3.md`, en esta misma carpeta.
