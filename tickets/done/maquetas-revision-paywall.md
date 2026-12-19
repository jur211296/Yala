---
id: maquetas-revision-paywall
status: done
area: "pro, paywall, web"
created: 2026-12-18
updated: 2026-12-18
card: YAL-609
source: "encargo 2026-12-18-revision-paywall-propuestas (Jürgen, decisión t2473u)"
---

# Revisión del paywall de Yala (iOS y web) y propuestas visuales

Solo revisión y propuesta: no cambió código, textos, pruebas ni precios.

**Artifact (público):** https://claude.ai/artifact/7271ZTgiNuSWJd9bN673BG — diagnóstico con capturas de hoy, tabla de las 10
referencias del hilo de @AIAdsApps más Mobbin, tres propuestas antes / propuesta en claro y oscuro, y un selector
sí / no / después por propuesta (base del artifact, colección `votos`, solo escribe el dueño).

## Recomendación, en orden

1. **«Hoy pagas S/ 0.00» y la fecha del cobro, junto al botón.** Una tarjeta sobre el botón en las tres hojas que
   comparten los planes (página de Pro, oferta tras registrar, hoja del final de Primeros pasos): importe de hoy, fecha
   del primer cobro e importe, y el aviso de 2 días antes. El anual cambia «Sale más barato por mes» por «Sale a S/ 8.32
   al mes · ahorras 35 %», siempre debajo del importe anual (App Store 3.1.2). La línea de tiempo de la página de Pro
   pasa a orden de calendario. Un solo nombre de botón: «Empezar mi mes gratis». Impacto alto, esfuerzo chico.
2. **«Tu Yala está listo» al final de Primeros pasos.** La tarjeta final cuenta lo que la persona configuró y enseña
   una fila de registro real de lo que Pro haría (voz → fila), en vez de la lista de funciones. Si no hizo nada, vuelve
   al texto de hoy. Impacto medio-alto, esfuerzo medio.
3. **Los candados Pro de la web llevan al iPhone.** QR en la computadora y botón en el celular que abren Yala Pro en el
   iPhone; «Entendido» pasa a «Ahora no». Mismo patrón en Yala IA, resumen con IA, Apuntar con IA y Salud financiera, y
   un botón en la tarjeta Pro del sitio. Hace falta un enlace universal a la página de Pro (hoy no existe). Impacto
   medio, esfuerzo chico.

Precios y planes, solo como sugerencia opcional: medir la prueba solo en el anual con una oferta de App Store Connect;
no quitar el mensual.

## Lo medido

- Capturas: Yala Dev en el simulador iPhone 17 Pro (iOS 27.2) de la Max con un conductor XCUITest temporal (no
  commiteado; copia en `~/Claude/entregas/2026-12-18-revision-paywall-propuestas/`), `-uitest-fake-prices` con y sin
  derecho a la prueba, temas Claro y Oscuro. Web: arnés local con los fakes de las pruebas; sitio con `astro dev`.
- Seis nombres distintos para el botón de compra en seis superficies.
- La línea de tiempo de la página de Pro pone «Hasta un día antes» después del cobro y no menciona el aviso.
- La App Store de Perú cobra S/ 12.90 al mes y S/ 99.90 al año (35 % de ahorro); `Configuration.storekit` tiene USD
  4.99 y 29.99 (49 %). El sitio coincide con la tienda.
- La app tiene 5.0 con 5 calificaciones y una reseña visible en la tienda de Perú: no alcanza para prueba social.
- El banner Pro del Panel no se puede fotografiar en el simulador de pruebas: no hay gancho `-uitest-*` que lo encienda.

## Rutas revisadas

- iOS: `Yala/App/Views/Settings/SubscriptionView.swift`, `Yala/App/Views/Subscription/ProPurchaseComponents.swift`,
  `Yala/App/Logic/PaywallPricingLogic.swift`, `Yala/App/Views/Subscription/SetupCompleteTrialOfferSheet.swift`,
  `Yala/App/Logic/SetupCompleteTrialOfferLogic.swift`, `Yala/App/Views/Subscription/ProTrialOfferSheet.swift`,
  `Yala/App/Views/Shared/ProUpgradeBanner.swift`, `Yala/App/Views/Shared/UpgradePromptSheet.swift`,
  `Yala/App/Views/Shared/MilestoneUpgradeSheet.swift`, `Yala/App/Services/ProUpsellService.swift`,
  `Yala/App/Services/StoreKitManager.swift`, `Yala/Configuration.storekit`.
- Web app: `webapp/src/client/app/Conciliador.tsx`, `webapp/src/client/i18n/areas/conciliador.ts`,
  `webapp/src/client/app/panel/InsightsIA.tsx`, `webapp/src/client/app/ChatIA.tsx`,
  `webapp/src/client/app/ajustes/Listas.tsx`, `webapp/src/client/app/SaludFinanciera.tsx`,
  `webapp/src/client/app/Onboarding.tsx`.
- Sitio: `Web/src/content/home.ts` (`plans`), `Web/src/components/home/Home.astro`, `Web/src/i18n/translations.ts`.
