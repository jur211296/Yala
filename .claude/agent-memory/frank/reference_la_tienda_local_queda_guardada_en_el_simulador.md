---
name: la-tienda-local-queda-guardada-en-el-simulador
description: Tras correr YalaTests, el simulador conserva la configuración de StoreKit local; test_paywallWithoutPrices cae ahí por entorno, y a cambio `simctl launch` ya trae precios y la hoja de canje
metadata:
  type: reference
  titulo: La tienda local queda guardada en el simulador
  indice: simulador-y-capturas
---

Las suites con `SKTestSession` (`VolverAProSandboxTests`, `OfertasProSandboxTests`) dejan `Configuration.storekit` guardada
para la app en ese simulador, y sigue ahí en los lanzamientos siguientes. Medido el 2026-12-28 (iOS 27.2):

- `ProConversionUpsellsUITests#test_paywallWithoutPrices_saysSoAndOffersRetry` exige que NO haya precios: cae en el simulador
  donde acaban de correr las unitarias y pasa en otro (el iPhone SE). Es entorno, no regresión.
- A cambio, ahí `simctl launch` trae los productos de la tienda local sin Xcode, y «¿Tienes un código?» abre la hoja de canje de
  Apple hasta confirmar la compra.
- La tienda local no mandó el mensaje de recuperación (`Message.winBackOffer`) en 22 s con una suscripción anual vencida.

**How to apply:** antes de perseguir ese rojo, repítelo en un simulador sin unitarias. Para probar compras a mano, usa el otro.
