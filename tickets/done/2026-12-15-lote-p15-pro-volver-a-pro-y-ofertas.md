---
id: 2026-12-15-lote-p15-pro-volver-a-pro-y-ofertas
status: done
priority: medium
area: subscription
created: 2026-12-15
updated: 2026-12-16
source: roadmap 2.4, lote P15 (card YAL-111, https://linear.app/yala-pe/issue/YAL-111)
---
# Lote P15 · Yala Pro: «Volver a Pro» y la comparación de ofertas con RevenueCat

Cards: YAL-41 («Volver a Pro», opción A: con el precio y sin prueba), YAL-46 (comparar ofertas: lo nuestro frente a
RevenueCat, con prueba en sandbox) y YAL-42 (ofertas y campañas: no se construye, queda en «Espera decisión»).

## Qué se hizo (2026-12-16)

- **«Volver a Pro» (YAL-41).** Quien ya tuvo Pro y hoy no lo tiene ve en la página de Pro «Vuelve a Yala Pro», «Todo lo
  que usabas, otra vez sin límites» y el botón «Volver a Pro», con el precio y sin prueba. En el momento de la oferta
  (final del paso 2 o del 7 de Primeros pasos) le sale la invitación a volver, que antes se callaba. Nunca tuvo, tiene
  hoy y reembolsado siguen igual. «Ya estuvo» sale del historial de compras de la App Store (una transacción del grupo
  sin revocar); sin historial, de que el teléfono vio Pro. Si la App Store aún le da la prueba, manda la prueba. Textos
  en `VolverAPro.strings`, 16 idiomas (es-AR con voseo).
- **Comparación (YAL-46).** Informe en `docs/propuestas/ofertas-pro-revenuecat/README.md` con dos esbozos de prototipo
  que no compilan ni se mergean como código. Recomendación: A, lo nuestro (StoreKit 2 + gateway). Medido en el
  sandbox de StoreKit: la señal «ya estuvo». No se probó el SDK de RevenueCat: pide proyecto y llave.
- **Ofertas y campañas (YAL-42).** No se construye: en «Espera decisión» con la pregunta A / B / A ahora y B después.

Pruebas: `YalaTests/VolverAPro/` (quién ve qué, cableado, 16 idiomas, y tres casos en el sandbox de StoreKit) y
`YalaUITests/VolverAPro/VolverAProUITests` (cuatro casos, con capturas).

Capturas: /Users/jur/Claude/entregas/lote-p15-pro-volver-a-pro-y-ofertas/evidencia (antes-1/despues-1 en claro, antes-2/despues-2 en oscuro, oferta-volver*).

## Decidido sin consultar

- Sin historial en este Apple ID pero con Pro visto en el teléfono (Pro de la cuenta de Yala u otro Apple ID), cuenta
  como «ya estuvo».
- Reembolsado ve «Suscribirse»: el reembolso no cuenta como haber estado.
- La invitación a volver reutiliza la hoja de la oferta (`ProTrialOfferSheet`), sin pantalla nueva.
- Fuera del `toca`, puntual: `StoreKitManager` (lee el historial), `UITestHooks` (`-uitest-pro-history`),
  `ContentView` (la invitación en el momento de la oferta), `YalaUITests/VolverAPro/` y el JSON de cobertura.
