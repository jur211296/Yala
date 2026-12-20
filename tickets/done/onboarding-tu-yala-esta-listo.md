---
id: onboarding-tu-yala-esta-listo
status: done
area: "pro, primeros pasos, paywall"
created: 2026-12-20
updated: 2026-12-20
card: YAL-639
source: "encargo 2026-12-20-onboarding-tu-yala-esta-listo (Jürgen, decisión t2492u: «Vamos con todo lo recomendado»)"
---

# Primeros pasos: «Tu Yala está listo» al cierre del onboarding

Propuesta 2 de la revisión del paywall (`tickets/done/maquetas-revision-paywall.md`, artifact
https://claude.ai/artifact/7271ZTgiNuSWJd9bN673BG), más lo de la propuesta 1 que vive en esta hoja. Las otras dos
propuestas van en sesiones aparte: el paywall de la app (YAL-637) y la web (YAL-638).

## Qué cambia para quien usa la app

- **Al terminar Primeros pasos (o el paso 2, donde hoy sale la oferta), la hoja dice «Tu Yala está listo»** y cuenta,
  con una marca por fila que entra una tras otra, lo que la persona dejó listo: su primera cuenta, que ya sabe
  registrar, lo que probó gratis (voz, foto, Yala IA), su presupuesto, pagos fijos, grupo, a dónde va su dinero y
  Yala en su pantalla de inicio. Solo lo HECHO: un «Ahora no» no cuenta.
- **Debajo, «Con Pro, así de rápido»:** la frase que diría («Almuerzo con Ana, 25»), la foto o el pedido a Yala IA, y
  un momento después la fila de registro que Yala anota sola (icono de categoría, título, «Comida · Con tu voz»,
  importe en su moneda principal y «Anotado»), con la mascota celebrándolo. Usa la manera que la persona probó
  primero; si no probó ninguna, la voz. «Ver todos los beneficios ›» sigue abriendo «Qué incluye Yala Pro».
- **Si no hizo nada, la hoja es la de siempre** (cabecera de hoy y los cuatro bloques de Pro).
- **«Hoy pagas S/ 0.00» junto al botón**, en los dos casos: el cero con el formato del precio de la tienda, la fecha y
  el importe del primer cobro («El 20 de enero pagas S/ 99.90 al año») y, si de verdad sale, «Te avisamos 2 días
  antes».
- **Línea de tiempo vertical en orden de calendario:** Hoy (empieza tu mes gratis) → la fecha del aviso (solo con
  permiso de avisos y si el aviso cae en el futuro) → la fecha del primer cobro con su importe. Sustituye a la línea
  de una sola fila.
- **Un solo texto de botón:** «Empezar mi mes gratis» (con otra duración o sin prueba, el de hoy).
- Con «Reducir movimiento», todo aparece quieto y ya puesto. Con la mascota apagada, no sale.

## Qué no cambió

Precios, planes, StoreKit, App Store Connect, cuándo y a quién sale la oferta, `ContentView`, los componentes
compartidos del paywall (`ProPurchaseComponents`, `ProTrialOfferSheet`, `SubscriptionView`) y `Localizable.strings`.

## Referencias de Mobbin (iOS)

Pantallas de cierre de onboarding personalizado:
- Buddy — «lo que vamos a activar», lista con marcas: https://mobbin.com/screens/cee7e093-e227-47a7-9cdf-4e7e43d04f65
- Structured — el plan listo como tarjeta con pasos: https://mobbin.com/screens/2ccea049-12ce-490a-a0a0-3b9ad0ae5ed7
- Liven — «tu programa está listo» con lo que incluye: https://mobbin.com/screens/73b8df64-3d5e-4f04-9562-01a7e906c079
- Runna — el plan con el nombre de la persona: https://mobbin.com/screens/7bac6f01-4822-4e44-abc7-8631520a7517

Ofertas de prueba con importe de hoy y línea de tiempo:
- Meetup — «Due today $0.00» y la fecha del cobro junto al botón: https://mobbin.com/screens/872b24fa-43b9-46d7-acce-3c6daba74e1f
- Mimo — hoy → aviso → cobro en vertical: https://mobbin.com/screens/e257555e-bd98-4163-b095-198a8c58473b
- Origin — la misma línea, en tarjeta: https://mobbin.com/screens/b3ebe000-42ff-431e-9d6b-8b27338ba9c5
- Blinkist — fechas reales en la línea: https://mobbin.com/screens/1c74c6aa-ae67-4bdf-811f-9019e3ad8564
- Monarch (finanzas) — «How your free trial works»: https://mobbin.com/screens/f4f97ca0-8e85-4609-8f21-c5c9902171d4
- YNAB (finanzas) — el mes gratis con la fecha de renovación junto al botón: https://mobbin.com/screens/d6c179ff-6587-4b17-aee1-eb836d5d5d7f

## Dónde

- `Yala/App/Views/Subscription/TuYalaEstaListo/` — lógica (`TuYalaEstaListoLogic`), textos (`TuYalaEstaListoText`) y
  piezas (`TuYalaListoCard`, `TuYalaDemoProCard`, `TuYalaHoyPagasCard`, `TuYalaCalendarTimeline`).
- `Yala/App/Views/Subscription/SetupCompleteTrialOfferSheet.swift` — elige «Tu Yala está listo» o la de siempre, monta
  «Hoy pagas» en la barra de abajo y la línea de tiempo nueva.
- `Yala/Resources/<16 idiomas>.lproj/TuYalaEstaListo.strings` — tabla propia.
- `YalaTests/OnboardingTuYalaEstaListo/TuYalaEstaListoTests.swift`.

## Capturas

iPhone SE (3.ª generación, iOS 27.2), Yala Dev con precios de prueba y el mazo completo, en claro, oscuro y texto
grande (AX L). Tres tramos de la hoja por variante (arriba, al bajar, al final):

- Antes: `capturas/2026-12-20-tu-yala-esta-listo/antes-{claro,oscuro,ax}-{1,2,3}.png`
- Después: `capturas/2026-12-20-tu-yala-esta-listo/despues-{claro,oscuro,ax}-{1,2,3}.png`

En el simulador no hay permiso de avisos, así que las capturas no enseñan la fecha del aviso en la línea de tiempo ni
«Te avisamos 2 días antes»: eso lo fijan las pruebas unitarias. El escenario de las capturas solo trae hechos la cuenta
y registrar (lo que deja `-uitest-setup-deck-at 8`), sin maneras de Pro probadas, así que la fila de ejemplo es la de
voz.

## Pruebas

- Nuevas, `YalaTests/OnboardingTuYalaEstaListo/` (4 suites): resumen de lo configurado y respaldo cuando no hizo nada,
  «Hoy pagas» (cero con el formato de 8 precios distintos, cuándo sale, textos en es-419), línea de tiempo (con y sin
  permiso, aviso en el pasado) y tabla en los 16 idiomas más el cableado de la hoja.
- `YalaUITests/Flows/Bienvenida23FinalUITests.swift`, `test_final_offer_seeAllBenefits_pushesAndComesBack`: sus dos
  líneas que exigían los bloques viejos («Anota sin teclear», «A tu estilo») al llegar con el mazo completo ahora
  exigen lo que sale en ese camino (lo configurado y la fila de lo que Pro haría). El resto de la prueba no cambió.
  Fuera del `toca:` del encargo; aprobado por Jürgen (opción A) en la sesión.
- Existentes que siguen en verde sin tocarlas: las de la oferta Pro, el paso 7, la mascota, el aviso de StoreKit, la
  paridad de traducciones y las de interfaz de la hoja (`setup_offer_title`, `setup_offer_features` y
  `setup_offer_timeline` conservan su sentido).
