# Ofertas de Yala Pro: lo nuestro (StoreKit 2 + gateway) frente a RevenueCat

Lote P15, 16-dic-2026. Cards: «Comparar ofertas de Pro» (se cierra con esto) y «Ofertas y campañas de Yala Pro» (queda en
«Espera decisión»). La propuesta visual para decidir es el artifact del cierre; esto es su respaldo en el repo.

## Qué se midió y qué no

| | Cómo |
|---|---|
| **Medido** | La señal «ya estuvo» en el sandbox local de StoreKit (`YalaTests/VolverAPro/VolverAProSandboxTests.swift`, `SKTestSession` sobre `Yala/Configuration.storekit`): tras usar el mes gratis, la cuenta pierde el derecho a la prueba y la suscripción vencida sigue en `Transaction.all`; un reembolso deja `revocationDate`, aunque llega a `Transaction.all` un instante después (la primera lectura aún sale sin revocar). Dos detalles medidos el 16-dic: el derecho a la prueba hay que releerlo con el producto pedido de nuevo tras la compra, y la prueba espera la revocación con un techo de 3 s. |
| **Medido en el repo** | El gateway ya verifica JWS de Apple (`gateway/src/storekit/`) y recibe App Store Server Notifications V2 (`POST /webhooks/appstore`, evento `appstoreNotification`). `Configuration.storekit` tiene vacías las ofertas de recuperación, de código y promocionales. |
| **Leído (fuente pública)** | Precio de RevenueCat (página de precios, 16-dic): gratis por debajo de 2.500 USD de ingreso mensual rastreado (bruto, antes de la comisión de Apple); desde ahí, 1 %. Criterios de las ofertas de recuperación de Apple (ayuda de App Store Connect): duración pagada mínima de 1 a 24 meses, tiempo desde la última suscripción de 1 a 24 meses, espera opcional entre ofertas. |
| **Inferido** | Quien solo usó la prueba (nunca pagó) **no** entra en una oferta de recuperación: Apple exige al menos 1 mes pagado. Por eso «Volver a Pro» se hizo con el precio normal, sin esperar a Apple. |
| **No se pudo** | El SDK de RevenueCat en marcha: exige un proyecto y una llave de RevenueCat, que no se crean en una sesión. El prototipo está escrito (`prototipo-b-revenuecat/`) y sin compilar. La oferta de recuperación y la promocional reales exigen configurarlas en App Store Connect. |

## Lado a lado

| Capacidad | A · Lo nuestro (StoreKit 2 + gateway) | B · RevenueCat |
|---|---|---|
| Oferta de introducción (mes gratis) | Ya funciona | Igual (es de Apple) |
| Códigos de oferta (Black Friday) | Hoja de Apple, sin servidor | Igual (es de Apple) |
| Oferta de recuperación (iOS 18+) | Se configura en App Store Connect; Apple la enseña sola | Igual, más su lectura en el panel |
| Ofertas promocionales | Endpoint nuevo en el gateway que firma con la llave .p8 | Las firma RevenueCat (se sube la .p8 a su panel) |
| Campañas con fecha y tope | Fila de configuración remota en el gateway (lo de hoy) | Panel con segmentos (Targeting) |
| Pantalla de pago sin build | No: cada cambio visual es build | Sí (Paywalls remotas) |
| Pruebas A/B | No | Sí (Experiments) |
| Analítica de ingresos | La telemetría propia + avisos de Apple | Gráficas listas (MRR, retención, conversión) |
| Coste con el tráfico de hoy | 0 | 0 mientras el ingreso bruto mensual siga bajo 2.500 USD |
| Coste a escala | 0 (horas nuestras) | 1 % del ingreso bruto mensual (10.000 USD → 100 USD/mes) |
| Privacidad | Nada sale de Yala y Apple | Las compras y un id de usuario van a RevenueCat: cambio de la política y de la etiqueta de privacidad |
| Peso y mantenimiento | Sin dependencias | SDK nuevo (dos paquetes) y otra fuente de verdad del «es Pro» que conciliar con la cuenta de Yala |
| Lo que exige del gateway | Firma promocional (un endpoint) y la campaña en su config | Nada nuevo; el webhook de RevenueCat si se quiere cruzar con la cuenta |

## Recomendación

**A, lo nuestro.** Las cuatro ofertas que pide la card de campañas (introducción, códigos, recuperación y promocionales)
son de Apple y funcionan igual por las dos vías. Lo que RevenueCat suma de verdad son las pantallas de pago remotas, las
pruebas A/B y sus gráficas. Con el tráfico de hoy, una prueba A/B no llega a una conclusión, y llevar las compras a un
tercero obliga a cambiar la política de privacidad. A cuesta un endpoint de firma en el gateway y configurar las ofertas
en App Store Connect. Conviene revisar B cuando la hoja de Pro tenga tráfico para probar variantes.

Decide Jürgen en la card «Ofertas y campañas de Yala Pro».
