---
id: 2026-12-27-ofertas-pro-banda-y-codigo
status: done
priority: medium
area: subscription
created: 2026-12-27
updated: 2026-12-28
source: Encargo «Ofertas de Yala Pro en la app», card YAL-42 (https://linear.app/yala-pe/issue/YAL-42), decisión B de Jürgen del 27-dic.
---
# Ofertas de Yala Pro en la app: banda con fecha límite y «¿Tienes un código?»

## Qué cambia para la persona

- **Sin campaña vigente (hoy):** la página de Pro es la de siempre, con «¿Tienes un código?» bajo «Restaurar compras». Abre
  la hoja de canje de Apple.
- **Ya estuvo en Pro:** aviso en el Panel con su último día y banda arriba de la página de Pro. El título y el botón siguen
  siendo «Vuelve a Yala Pro» y «Volver a Pro»; cambian el precio del plan y «Hoy pagas».
- **Pro hoy con el mensual:** tarjeta para pasar al anual con la oferta. Al anual no se le ofrece nada.
- **Nunca tuvo Pro:** solo el mes gratis, aunque haya una campaña.
- La hoja de recuperación que Apple enseña sola ya no sale; las de cobro fallido y subida de precio, sí.

## Cómo está hecho

- `Yala/App/Logic/OfertasPro/`: la campaña (`ProCampaign`), a quién le toca (`ProCampaignLogic`), qué se enseña y el tope de
  veces (`OfertasPro`), la firma (`FirmaDeOfertaClient`) y el freno de Apple (`MensajesDeApple`).
- `StoreKitManager.purchase(oferta:)`: si la oferta no se puede aplicar, no se compra nada y se dice. Nunca cobra el precio
  normal a quien tocó uno rebajado.
- Una campaña mal formada se descarta sola: no se lleva los interruptores que viajan en el mismo `/config`.

## Medido en la tienda local de Xcode (iOS 27.2, 28-dic-2026)

| Duda de la maqueta | Resultado |
|---|---|
| Pasar del mensual al anual con oferta | **Se cobra y empieza en el momento**, no en la próxima renovación. En App Store Connect el anual es nivel 1 y el mensual nivel 2 (leído ese día). La maqueta decía «Hoy no pagas nada»; ahora dice «Empieza hoy. Apple te devuelve lo que no usaste del plan mensual.» |
| La promocional a quien nunca tuvo Pro | Apple la rechaza. A quien se le venció, le vale. |
| La de recuperación | Solo para el **mismo plan** que venció: la del anual no le toca a quien tenía el mensual, y ahí va la promocional. |
| Recuperación con solo la prueba gratis | La tienda local la da; la ayuda de Apple pide un mes pagado. Decide Apple; Yala usa lo que diga. |
| Código de oferta | Vale también a quien nunca tuvo Pro. La hoja de canje llega hasta la confirmación de compra. |

**Sin comprobar:** que un código se sume al mes gratis; el freno de la hoja de recuperación con la hoja de verdad (la tienda
local no la mandó); y una compra con la firma del gateway, que pide la llave y una oferta en App Store Connect.

## Encontrado

- `ProConversionUpsellsUITests#test_paywallWithoutPrices_saysSoAndOffersRetry` cae si corre en el simulador donde acaban de
  correr las unitarias: la tienda local queda guardada y sí hay precios. Pasa en otro simulador. Ya podía pasar con las
  pruebas de «Volver a Pro».

## Pendiente fuera de este ticket

- Desplegar el gateway con `pro.campaigns` (Dan), la llave de compras y una oferta en App Store Connect. Hasta entonces no hay
  banda ni aviso; el enlace del código sí funciona.
