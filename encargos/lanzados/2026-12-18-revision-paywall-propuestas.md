Yala
# Revisión del paywall de Yala y propuestas visuales (iOS y web)
---
toca: tickets/done/maquetas-revision-paywall.md
cierre: cierra-sola
esfuerzo: high
card: YAL-609
escrito: 2026-12-18
release: no
pruebas-ui: no
---

Fecha: 2026-12-18

Escrito: 2026-12-18 17:35 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en `origin/2.4` antes de auditar.

Sesión de SOLO revisión y propuesta visual. Autorizada por Jürgen el 18-dic a las 17:30 Lima desde el teléfono: «Podríamos encolar una revisión a ver si se proponen cambios» (decisión `t2473u`, recibo `01MA5MG6KV1QAFWZCPKC5F1KJV`).

Card en Linear (Media, v2.4): **YAL-609** — Revisión del paywall de Yala (iOS y web) y propuestas visuales con referencias de X y Mobbin. https://linear.app/yala-pe/issue/YAL-609/revision-del-paywall-de-yala-ios-y-web-y-propuestas-visuales-con

## Contexto
Jürgen compartió el hilo de X https://x.com/wesleykeetch/status/2133728823749284205 (que cita a @AIAdsApps) con 10 paywalls de referencia y su técnica principal. Se le resumió y se le propusieron cuatro ideas para Yala: línea de tiempo de la prueba con fecha exacta de cobro y «Hoy pagas $0.00» (Headspace + Cal AI), abrir al final del onboarding con «Tu espacio está listo» reflejando lo que ya configuró (Calm), una reseña real de 5 estrellas justo encima del precio (Flo) y un resultado visual concreto en vez de una lista larga de funciones (Speak). Pidió encolar una revisión para ver si se proponen cambios. No se construye nada en la app.

Dónde vive hoy el paywall (revisado en `origin/2.4` el 18-dic; confírmalo al empezar):
- **iOS · página de Pro / paywall:** `Yala/App/Views/Settings/SubscriptionView.swift`; piezas compartidas de las hojas de compra en `Yala/App/Views/Subscription/ProPurchaseComponents.swift`; textos y precios en `Yala/App/Logic/PaywallPricingLogic.swift` (ahorro del anual, días de prueba que se pueden prometer).
- **iOS · oferta al final de Primeros pasos:** `Yala/App/Views/Subscription/SetupCompleteTrialOfferSheet.swift` (anual preseleccionado «El más elegido», línea de tiempo hoy · aviso · primer cobro, beneficios en `Yala/App/Views/Subscription/OfertaProBeneficios/`), textos en `Yala/App/Views/Onboarding/PrimerosPasos/PulidoPrimerosPasosPaywallText.swift` y `Yala/Resources/es-419.lproj/PulidoPrimerosPasosPaywall.strings`.
- **iOS · otros momentos de venta:** `Yala/App/Views/Subscription/ProTrialOfferSheet.swift` (tras guardar un registro), `Yala/App/Views/Shared/ProUpgradeBanner.swift`, `Yala/App/Views/Subscription/MascotaPro/MascotaProOferta.swift`, `Yala/App/Services/ProUpsellService.swift`, `Yala/App/Views/Onboarding/PrimerosPasos/CourtesyTrial.swift`, `Yala/App/Views/Subscription/SubscriptionSuccessView.swift`.
- **Planes y precios:** `Yala/Configuration.storekit`: mensual `com.yala.pro.monthly` USD 4.99 y anual `com.yala.pro.yearly` USD 29.99, los dos con 1 mes de prueba gratis.
- **Web (app):** no hay paywall ni cobro propio. La web enseña bloqueos Pro que remiten al iPhone: candado del conciliador en `webapp/src/client/app/Conciliador.tsx` y `webapp/src/client/i18n/areas/conciliador.ts` (`proCuerpo`, `proBeneficio`, `proIphone`), análisis con IA en `webapp/src/client/app/panel/InsightsIA.tsx`, y Ajustes en `webapp/src/client/app/ajustes/Listas.tsx` con `proNota`: «Tu plan se compra y se gestiona en el iPhone, en Ajustes › Yala Pro.». Onboarding web: `webapp/src/client/app/Onboarding.tsx`.
- **Web (sitio público):** sección de planes en `Web/src/content/home.ts` (`plans`, «1 mes de prueba gratis…»).
- **Trabajo previo a no repetir:** `docs/maquetas/oferta-pro-primeros-pasos/`, `docs/propuestas/maquetas-oferta-pro-y-mazo-centrado-2026-11-25/NOTA.md`, `docs/maquetas/primeros-pasos-paso-7-y-prueba/`, encargos `2026-11-25-pulido-textos-primeros-pasos-y-paywall` y `2026-12-16-lote-p15-pro-volver-a-pro-y-ofertas` (`docs/propuestas/ofertas-pro-revenuecat/`). La card YAL-42 (ofertas y campañas de Pro) es aparte: no la muevas.

## Objetivo
Auditar el paywall actual de Yala (iOS y web, planes y precios actuales, flujo al final del onboarding y desde los bloqueos Pro) y proponer cambios concretos y priorizados que mejoren la conversión sin cambiar el modelo de precios, salvo como sugerencia opcional.

## Referencias obligatorias
1. **REGLA DURA · MOBBIN EN DISEÑO:** antes de proponer, consulta Mobbin (MCP de Mobbin, o mobbin.com en el navegador) buscando paywalls, ofertas de prueba y pantallas de planes de apps de finanzas personales y de suscripción, como referencia visual y de flujos. Nombra en el artifact las apps y pantallas usadas. Si Mobbin no tiene sesión, dilo en el cierre y sigue con las referencias de abajo y `~/Claude/referencias-ui/`.
2. **Las 10 referencias del hilo de X (@AIAdsApps):**
   1. Duolingo: ancla de precio (el plan más caro arriba como «Mejor valor»).
   2. Headspace: línea de tiempo de la prueba en 3 pasos (hoy desbloqueas, recordatorio, cobro).
   3. Cal AI: fecha exacta del primer cobro y «Sin pago hoy» justo sobre el botón.
   4. Calm: remate del onboarding, «Tu plan/espacio está listo», usando lo que la persona configuró.
   5. Strava: upsell o combo arriba del plan individual.
   6. Flo: una reseña de 5 estrellas encima del precio, interruptor de prueba gratis y precio por mes.
   7. Babbel: sin plan mensual; planes de varios meses mostrados siempre por mes.
   8. Speak: gráfico de resultado «con la app vs. por tu cuenta» en vez de solo lista de funciones.
   9. Peloton: nombres de planes por perfil o situación.
   10. Remini: antes/después visual, «Hoy pagas $0.00» y precio semanal/mensual.
   Para cada una: qué hace, si ya existe en Yala (por ejemplo la línea de tiempo ya está en `SetupCompleteTrialOfferSheet`), si aplica, y por qué sí o por qué no.

## Qué se pide
1. **Diagnóstico del paywall actual**, con capturas frescas: iOS (página de Pro, oferta al final de Primeros pasos, oferta tras registrar, banner del Panel, hoja de función Pro) para quien tiene derecho a la prueba y para quien no; web (bloqueos Pro del conciliador y de la IA, Ajustes › Yala Pro, onboarding web) y la sección de planes del sitio público. Qué ve la persona, qué promete cada texto, dónde hay fricción o información que falta.
2. **Tabla de patrones:** las 10 referencias + lo encontrado en Mobbin, con «ya está en Yala / aplica / no aplica» y el motivo (incluye normas de App Store 3.1.2 sobre prueba y precio, si alguna propuesta las roza).
3. **2–3 propuestas visuales concretas**, cada una lado a lado **antes vs. propuesta**, para iOS y, donde tenga sentido, para la web (bloqueos Pro que hoy solo remiten al iPhone). Copy en español neutro latinoamericano, con piezas reales de la app (colores, tipografía SF Rounded, componentes), en claro y oscuro. Sin textos superpuestos, sin capturas viejas, rotas o de otra versión.
4. **Recomendación priorizada** arriba del todo: qué cambiar primero, impacto esperado y esfuerzo (chico/medio/grande). Cualquier cambio de planes o precios va aparte, marcado como sugerencia opcional.

## Entregable obligatorio (REGLA DURA · ENTREGABLES VISUALES)
- Un **artifact visual de Claude** (nunca solo Markdown ni PDF) con el diagnóstico, la tabla de patrones y las 2–3 propuestas antes vs. propuesta. Al final, un selector sí / no / después por propuesta guardado en la `db` del artifact (escritura solo del dueño), como en `feedback_propuestas_como_artifact_visual`.
- Deja en la card YAL-609 un comentario con el link del artifact (`tablero comentar YAL-609 "…" --agente frank`).
- **NO modificar código de la app ni precios de StoreKit/Stripe.** Solo dejar la nota de cierre en `tickets/done/maquetas-revision-paywall.md` (prefijo `maquetas-` para evitar choque con `backlog/`), con el link del artifact, la recomendación y las rutas revisadas.

## Qué NO hay que tocar
- Código de la app iOS, webapp, sitio Web, textos de localización, pruebas, proyecto de Xcode, productos o precios de StoreKit/Stripe. El único archivo del repo que se escribe es `tickets/done/maquetas-revision-paywall.md` (más `encargos/lanzados/` que mueve el cierre).
- No compres nada, no inicies pruebas reales con cobro, no toques producción.
- No muevas YAL-42 ni otras cards de Pro.

## Capturas y dispositivos
- Si necesitas capturas frescas de Yala Dev, tienes permiso para usar 1 simulador o el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (`python3 ~/.claude/hooks/candado_dispositivo.py estado`), sigue con simulador sin reintentar en bucle.
- Reglas del iPhone 14 de QA: solo `Debug-Dev` y cuenta `test@yala-app.pe`; nunca instales un build Debug encima del Yala de TestFlight; no toques datos reales; nada en Compartido ni en grupos reales; no cierres sesión, no restaures, no desinstales ni actualices TestFlight. Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Si compilas: pipeline serial de Yala (limpiar → compilar con `-jobs 2` sin simulador encendido → encender 1 → capturar → apagar). Los precios en simulador: ver `.claude/agent-memory/frank/reference_precios_en_el_simulador_con_sktestsession.md`. Para la web: `.claude/agent-memory/frank/reference_capturas_de_yala_web_sin_staging.md`.
- Al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Reglas de la sesión
- Rama base: `2.4`. Un solo rebase sobre `origin/2.4` antes de abrir el PR.
- PR solo de la nota, contra `2.4`, con auto-merge apenas quede abierto; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR: `Closes YAL-609`.
- Commits y PR sin firma de IA. Español neutro latinoamericano en todo lo que lea Jürgen.
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar». Nada que gaste dinero.
- No toques los `.ckdb` sin commitear de `~/Yala`.
- Termina con `/cerrar-total`.

## Cómo se sabe que está bien
- Existe el artifact visual con link en YAL-609: diagnóstico de iOS y web con capturas frescas, tabla de las 10 referencias + Mobbin (aplica / no aplica / ya está), 2–3 propuestas antes vs. propuesta legibles en el celular, sin textos superpuestos, y recomendación priorizada.
- Ningún archivo de código ni de precios cambió (`git diff origin/2.4 --stat` solo muestra la nota).
- `tickets/done/maquetas-revision-paywall.md` existe con el link del artifact; PR mergeado o en auto-merge; cierre con `/cerrar-total`.

## Paso 0 — decisiones

> Resueltas por la sesión (modo semi, encargo sin preguntas abiertas): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Cabe en una sesión?** → Sí. Es auditoría + propuesta visual; el único fichero del repo es la nota de cierre.
Por qué: no hay construcción. Alternativa descartada: partir en dos encargos (iOS / web), sin motivo de tamaño.

**D2 · ¿Capturas en simulador o en el iPhone 14?** → Simulador (iPhone 17 Pro de la Max, Yala Dev) con un conductor XCUITest temporal que no se commitea.
Por qué: los ganchos `-uitest-fake-prices [trial-used]`, `-uitest-setup-deck-at 8` y `-uitest-trial-offer` dan cada estado con y sin derecho a la prueba sin comprar ni tocar datos reales. Alternativa descartada: el iPhone 14, que no puede fingir «ya usó la prueba» sin una cuenta de Sandbox gastada.

**D3 · ¿Capturas de la web?** → Arnés local con los fakes de las pruebas (`~/Claude/entregas/2026-12-18-lote-web-conciliador-pro-saldo-grupos-boleta/arnes/`), sin staging ni gasto; el sitio público, con su build local.
Por qué: es el arnés medido hoy mismo. Alternativa descartada: producción, que exige sesión real.

**D4 · ¿Qué cuenta como «propuesta»?** → Tres, priorizadas: (1) oferta del final de Primeros pasos con fecha exacta de cobro y «Hoy pagas USD 0,00»; (2) página de Pro con precio por mes del anual, ancla y una prueba social real (o ninguna); (3) bloqueos Pro de la web que expliquen el valor y lleven al iPhone con un QR/enlace. Precios y planes, aparte como sugerencia opcional.
Por qué: el encargo pide 2–3 y que no se toque el modelo de precios. Se ajustan tras ver las capturas.

**D5 · ¿Reseñas?** → Solo reales. Si no hay reseñas de la App Store que se puedan citar, la propuesta lo marca como pendiente de Jürgen y no inventa ninguna.
Por qué: Normas App Store y la regla de no fabricar.

**D6 · Selector sí / no / después** → `db` del artifact con regla `votos` lectura `view`, escritura `owner`, un documento por propuesta.
