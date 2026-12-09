Yala
# Integraciones 2.4 (parte 2 de 3): guías de pasos exactos, con Atrás y Siguiente
---
toca: Yala/App/Views/Settings/IntegracionesGuia/, Yala/App/Logic/IntegracionesGuia/, Yala/App/Views/Settings/AtajoBanco/BankNoticeBankView.swift, Yala/App/Views/Settings/AtajoBanco/BankNoticeChoiceLogic.swift, Yala/App/Views/Settings/AtajoBanco/BankNoticeGuideVersion.swift, Yala/App/Views/Settings/AtajoBanco/BankNoticesView.swift, Yala/App/Views/Settings/BankEmailForwardingView.swift, Yala/App/Views/Settings/ApplePayAutomationGuideView.swift, Yala/App/Views/Settings/SiriShortcutsView.swift, Yala/App/Views/Settings/ConectaTuIA/ConectaTuIAGuide.swift, Yala/App/Views/Settings/ConectaTuIA/ConectaTuIAView.swift, Yala/App/Views/Settings/TutorialsListView.swift, Yala/App/Intents/BankNoticeIntent.swift, Yala/App/Views/Profile/ProfileView.swift, YalaTests/IntegracionesGuia24/, YalaUITests/IntegracionesGuia24/, capturas/2026-12-08-integraciones-2-4-parte-2/, tickets/backlog/2026-12-07-maquetas-integraciones-2-4.md, tickets/done/2026-12-08-integraciones-2-4-parte-2.md, Yala/Resources/de en-GB en es-419 es-AR es-ES es fr it ja nl pl pt-BR pt-PT pt zh-Hans.lproj/IntegracionesGuias24.strings
esfuerzo: high
cierre: cierra-sola
card: tablero-integraciones-2-4-parte-2-guias-de-pasos-8ksw
depende: Yala/integraciones-2-4-parte-1-pagina-y-detalle
---

Pedido de Jürgen (8-dic, 07:10 Lima, t2318u): aprobó la ronda 2 de las maquetas de Integraciones con todas las opciones recomendadas. Esta sesión **construye las guías**. Es la parte 2 de 3 y va **después** de la parte 1 (`Yala/integraciones-2-4-parte-1-pagina-y-detalle`), que deja la página, el detalle y el «?», con «Empezar» abriendo las guías de hoy. Antes de empezar, lee en `origin/2.4` lo que la parte 1 dejó y construye encima; si no llegó a mergearse, avisa con `BLOQUEANTE:`.

Card: `tablero-integraciones-2-4-parte-2-guias-de-pasos-8ksw`. Enlázala al PR.

## Lo que Jürgen eligió (las 16 opciones recomendadas de la ronda 2; no las cambies ni las reinterpretes)
Artifact https://claude.ai/artifact/EPcmRBsPrHUSnnjgbMfZZq (fuente `docs/propuestas/integraciones-2-4/ronda-2/index.html`, PR #1393, ya en `origin/2.4`) y ticket `tickets/backlog/2026-12-07-maquetas-integraciones-2-4.md` (léelo entero: es la lista de lo que se construye, con pruebas y criterios). Jürgen dijo el 8-dic (07:10 Lima, t2318u): «todo ok, podemos empezar a encolar trabajo», con la recomendada en cada tema:
1. **Cómo se va de la fila a la guía:** la fila abre **siempre su detalle**; la guía se abre con «Empezar».
2. **Interruptor dentro del detalle, sin servidor:** Avisos (por app) y Apple Pay pausan; en las IA, apagarlo desconecta, con confirmación; Correos sin interruptor (se deja de reenviar borrando el filtro).
3. **«?»:** una sola hoja con una sección por integración.
4. **Nombres:** «Integraciones» · «Avisos de apps» · «Correos» · primer grupo «Se anotan solos» (y «Asistentes»).
5. **Chip de Correos:** «Leyendo 3 correos».
6. **Avisos de apps:** se elige la **app** (Yape, tu banco u «Otra app»); el campo «Banco» de Atajos pasa a llamarse «App».
7. **Cómo se dice qué lee Yala:** «tu iPhone le pasa el texto de la notificación a Yala» (no «Yala lee tu pantalla»: Yala no ve la pantalla).
8. **Qué pasa con lo que Yala entiende:** «deja el gasto en tu Bandeja para que lo revises» (no «lo guarda»).
9. **Palabras que solo conoce quien usa Yala:** la mezcla de la tabla «Textos» del artifact (palabra simple donde se puede; explicación la primera vez para Bandeja, Atajos, Pro).
10. **Facilidades:** lo que ya existe + «Copiar «Yala»» + «Mandarme el enlace» + interruptor de Apple Pay (S). **No** el atajo ya creado (queda para después, hay que medirlo antes).
11. **Correos de cualquier remitente:** ajustar la lectura del servidor a recibos (Rappi, Uber…) y probarla.
12. **Varios remitentes en Gmail:** un filtro por remitente, repitiendo el paso.
13. **Siri sin guía en la web:** el botón lleva al índice `https://yala-app.pe/guias/`.
14. **Nombres de las guías de la web:** renombrarlas con la versión y redirigir las viejas (eso lo hace la web, no esta sesión).
15. **Código QR:** en la guía de la web; abre en el iPhone la guía de Yala en ese paso (lado web y enlace propio, aparte).
16. **Acción de Atajos:** conserva su nombre «Registrar movimiento desde texto» (no se renombra; no hay que regrabar guías ni videos).

## Diseño primero y voz de marca
Jürgen pidió que la UX sea clara e intuitiva, con **palabras simples, siempre**, y que se vea como el resto de Yala. Antes de escribir lógica, deja el diseño resuelto y revisado en pantalla. Reutiliza los componentes, espaciados, tipografías, íconos y colores que la app ya usa (la maqueta de la ronda 2 ya está en ese estilo; mapea lo que no coincida y no metas colores nuevos). Compara cada pantalla con la maqueta **y con las pantallas vecinas** de Ajustes. Revisa claro y oscuro, letra grande hasta AX5, iPhone SE y Pro Max, VoiceOver (cada fila y chip dicen qué son y qué pasa al tocar), reducir movimiento, toques de 44 pt, idiomas largos (alemán y francés no cortan ni se pisan) y los estados vacío, sin conectar, conectado, en pausa, error y sin cuenta. Corrige lo que se vea apretado o distinto antes de seguir.
Todo texto sigue `docs/planning/BRAND-VOICE.md` (§2.1 a 2.4, §4.4, **§8 frases prohibidas**: nada de «Debes» / «Tienes que», «Es fácil» / «Es simple», «transacción»; «registro» o «gasto» y no «movimiento» para lo que la persona anota; «moneda» y no «divisa»; §10 lista de comprobación) y `docs/glosario.md` (`grep -i <término>`, no entero). Palabras simples. **Nunca «Me trabé» ni «trabe»**: el botón es «¿Tienes problemas?». Los textos salen de la tabla «Textos» del artifact; si cambias alguno, anótalo en el cierre con la regla de la voz de marca.
Capturas **antes** (la app de hoy: Perfil con sus cuatro filas y las guías actuales) y **después** (claro y oscuro) en la carpeta de capturas de este encargo; van en el artifact del cierre como antes y después.
## Qué se construye (parte 2)
- **Un solo componente de guía** nuevo en `Yala/App/Views/Settings/IntegracionesGuia/`, **sobre** `YalaStepGuide` y `StepGuideProgressStore` **sin modificar** `DesignSystem/StepGuide.swift` (lo usan los tutoriales; si hace falta un cambio ahí, `BLOQUEANTE:`). Arriba: «Salir» (guarda el avance), el nombre de la guía, «x de n» y unas rayitas que llevan a **un paso ya visto**. Un paso por pantalla, con **dibujo sin texto incrustado**, el nombre **exacto** de lo que se toca y **en qué app se hace**. Abajo, siempre, **«‹ Atrás» y «Siguiente ›»**. El último paso **espera el primer gasto** de esa fuente y lo celebra (confeti y el gasto ya en la Bandeja).
- **«¿Tienes problemas?»** en cada paso (hoja de la parte 1) en lugar de cualquier «Me trabé».
- **Las siete guías con los pasos exactos de la sección «Pasos exactos» del artifact**: Avisos de apps, Apple Pay, Correos (Gmail, Outlook, iCloud), Claude, ChatGPT, Grok y Siri. Cada paso con su fuente y si se vio en un iPhone. **Los pasos de Apple Pay desde «Cartera» y los menús de Claude, ChatGPT y Grok no se han verificado en un iPhone:** mídelos en el simulador o mirando el iPhone 14 (solo mirar; sin conectar nada ni crear automatizaciones reales) y, lo que no puedas ver, deja el paso marcado «sin verificar en un iPhone» en el cierre y no inventes el nombre de un botón. Se corrigen dos nombres de iOS en la app: **«Mostrar vista previa» → «Previsualización»** y **«Wallet» → «Cartera»** (vistos en iOS 27.2.1).
- **Facilidades elegidas:** botón «Copiar «Yala»» para el buscador de Atajos, «Mandarme el enlace» (hoja de compartir) en el paso de Gmail, y lo que ya existía (abrir la app, copiar la dirección y el texto). Un filtro de Gmail por remitente, repitiendo el paso. **No** el atajo ya creado (no se eligió).
- **Avisos de apps:** el primer paso pide la **app** (Yape, tu banco u «Otra app»), no el banco; el campo «Banco» de la acción de Atajos pasa a llamarse **«App»** en `BankNoticeIntent.swift`: **cambia solo el título visible del parámetro, no su identificador**, para que las automatizaciones que ya existen sigan funcionando (pruébalo). La acción **conserva su nombre «Registrar movimiento desde texto»**. Con «Otra app», lo que llega va a la Bandeja para completar.
- **Correos de cualquier remitente** en el texto de la guía (el servidor lo ajusta la parte 3; mientras no esté desplegado, no prometas lo que la lectura aún no hace: dilo en el cierre).
- **Entradas que abren las guías:** Tutoriales (`TutorialsListView.swift`), las pantallas viejas de cada guía (que pasan a abrir el componente nuevo; borra una vista vieja solo si ya nada la usa, y dilo en el cierre) y, si hay otros puntos de entrada (Bandeja, Primeros pasos), lista cuáles son y `BLOQUEANTE:` si están fuera del `toca:` (no toques `InboxView.swift`: lo usa la sesión de notificaciones).
- **QR de la web:** del lado de la app, deja la **lógica pura** que lee un enlace de Yala de guía y paso (por ejemplo `https://yala-app.pe/guias/<guía>/?paso=3`) y lo traduce a «abrir esa guía en ese paso», con sus pruebas. El cableado en el arranque de la app (`YalaApp.swift`) y el archivo de asociación del sitio quedan **fuera**: anótalos como «Para Jhon y Dan» en el ticket y en el cierre.
- Textos en `IntegracionesGuias24.strings` en los 16 idiomas. Todo texto con la voz de marca, palabras simples, sin «Me trabé».

## Para Jhon y para Dan (no lo hagas tú)
La web (`Web/`) es de Jhon: renombrar las guías «Aviso del banco» y «Correo del banco» con sus direcciones y redirección desde las viejas, corregir «Previsualización» y «Cartera» en sus pasos, y un QR por guía. Hay una card y una nota para él (`~/Claude/entregas/2026-12-08-construir-2-4/nota-para-jhon-guias-web.md`). **Las direcciones de la web que la app usa salen de la tabla única de la parte 1**: si Jhon cambia una dirección, se cambia ahí. Despliegues: Dan.

## Criterios de aceptación
Los 7, 8, 9 y 10 del ticket (todas las guías con el mismo componente; Atrás y Siguiente siempre abajo; rayitas que saltan a un paso visto; «Salir» guarda y «Seguir donde quedaste» retoma; la app de cada paso a la vista; «¿Tienes problemas?» a la guía de la web; el último paso celebra el primer gasto con el gasto en la Bandeja; ningún texto usa «Me trabé» ni «movimiento» para lo que se anota; claro y oscuro, AX5 y VoiceOver), más: Avisos de apps pide la app y no el banco; una automatización de Atajos ya creada antes del cambio sigue funcionando; los pasos exactos coinciden con la sección «Pasos exactos» o la diferencia está explicada en el cierre.

## Pruebas
Unit en `YalaTests/IntegracionesGuia24/`: avance y retomar, saltar a un paso visto, paso final por fuente, lectura del enlace de guía y paso, elección de app → `BankNoticeIntent`. XCUITest en `YalaUITests/IntegracionesGuia24/`: recorrer una guía con Atrás y Siguiente, «Salir» y «Seguir donde quedaste», y hasta el paso que escucha con un aviso de ejemplo (sembrado desde archivos nuevos de `Yala/App/Logic/IntegracionesGuia/`; no toques `UITestHooks.swift`). iPhone 14 por DeviceMCP (no bloquea el merge): solo mirar pantallas; una automatización real que llegue con el teléfono bloqueado **no** se crea ni se prueba en el teléfono de Jürgen: déjala como paso de QA manual para él.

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

## Paso 0 — decisiones (resueltas en semi; lo de fuera del toca, consultado al bot)

1. **Base.** La parte 1 (PR #1399) está en cola de auto-merge y aún sin mergear: la rama nace de su cabeza y se rebasa sobre `origin/2.4` cuando entre (`depende:` lo permite). No es BLOQUEANTE.
2. **Componente.** `IntegracionGuiaView` nuevo, un paso por pantalla. Reusa `StepGuideProgressStore` (mismo almacén y regla de borrar al terminar) sin tocar `StepGuide.swift`; la lista con hilo de `YalaStepGuide` no encaja con «un paso por pantalla» y no se usa.
3. **Cinco guías para siete integraciones**: Claude, ChatGPT y Grok comparten una que pregunta cuál usas (como la maqueta).
4. **Avance.** Apple Pay y Correos guardan con sus claves de antes (`applePay`, `bankEmailGmail`) para que «Seguir donde quedaste» de la parte 1 las vea. Avisos, IA y Siri con claves nuevas; para que el detalle lo enseñe también ahí se tocan `IntegracionesEstado.swift` e `IntegracionDetalleView.swift` (autorizado por el bot: el ticket ya lo pide).
5. **Pantallas viejas.** `BankNoticesView`, `ApplePayAutomationGuideView`, `BankEmailForwardingView` y `ConectaTuIAView` (en Ajustes y en la hoja de la Bandeja) pasan a abrir la guía nueva. `SiriShortcutsView` se queda (es el catálogo de atajos y su FAQ) con «Ver los pasos» arriba. `BankNoticeBankView` (Cuenta para Yape) se queda con la cuenta, el estado y la prueba; sus pasos viejos pasan a «Ver los pasos». Pruebas de interfaz viejas que se rompen: autorizadas por nombre por el bot.
6. **Último paso.** «Verlo en la Bandeja» (sale de Ajustes y abre la Bandeja con la vía de «Hacerlo ahora») y «Terminar». No se guarda el gasto desde la guía: aprobar exige las comprobaciones de la Bandeja (cuenta archivada, duplicado, moneda) y la decisión 8 dice «deja el gasto en tu Bandeja para que lo revises».
7. **«Probar con un aviso de ejemplo»** lee el ejemplo y dice qué entendió, sin guardar (como hoy). La celebración solo sale con un gasto real (o el sembrado de XCUITest).
8. **Confirmación de Gmail.** Desde 2025 Gmail manda un enlace, no un código: el paso ofrece el enlace, el código si llega, o buscar otra vez (`GmailConfirmationStepLogic`). Difiere del texto de la maqueta; va en el cierre.
9. **iOS 26** sigue soportado: los pasos de Atajos usan los textos de iOS 26 que ya existen y el de «elige la app» va dentro de «Notificación».
10. **«Banco» → «App»** en la acción: solo el título visible (tabla nueva), mismo identificador `bank` y mismos valores; «Otro banco» → «Otra app».
11. **Correos de cualquier remitente** en el texto (decisión 11); la lectura de recibos es de la parte 3: «Para Dan» en el cierre.
12. **Tutoriales**: sección «Integraciones» con las cinco guías; Apple Pay sale de su categoría para no estar dos veces.
13. **Enlace del QR**: solo la lógica pura (`IntegracionGuiaEnlace`); el cableado en `YalaApp.swift` y el archivo de asociación, «Para Jhon y Dan».
