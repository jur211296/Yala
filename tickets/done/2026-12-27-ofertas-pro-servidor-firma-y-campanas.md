---
id: 2026-12-27-ofertas-pro-servidor-firma-y-campanas
status: done
priority: medium
area: subscription
created: 2026-12-27
updated: 2026-12-27
card: "YAL-786"
source: "Encargo 2026-12-27-ofertas-pro-servidor-firma-y-campanas"
---

# Servidor de ofertas de Yala Pro: firma y campañas con fecha

## Qué cambia para quien usa la app

Nada todavía. El servidor ya sabe anunciar campañas de Yala Pro y firmar su oferta, pero sale sin ninguna campaña y sin
llave. Lo que se verá lo construye la pieza de la app (YAL-42).

## Qué se hizo

- `GET /config` trae `pro.campaigns`: título, oferta, público, momento, fechas y tope de frecuencia. Lista vacía de fábrica.
- `POST /v1/pro/offer-signature` firma la oferta de una campaña vigente. Pide la sesión de App Attest y tiene límite.
- No se admite una campaña para quien nunca tuvo Pro.
- Contrato para la app: `docs/propuestas/ofertas-pro-revenuecat/contrato-servidor.md`.

## Falta hacer a mano

1. **Llave de compras dentro de la app.** App Store Connect → Usuarios y acceso → Integraciones → Compras dentro de la app.
   Se crea ahí y se descarga el `.p8` (una sola vez). No sirve la de la API de App Store Connect. Se apuntan el Key ID y el
   Issuer ID de esa página.
2. **Ofertas promocionales.** App Store Connect → suscripción de Yala Pro → oferta promocional, con el precio que decida
   Jürgen. Su identificador es el `offerId` de la campaña.
3. **Configurar el gateway.** `IAP_KEY_ID` e `IAP_ISSUER_ID` en `gateway/wrangler.toml`; el `.p8`, como secreto
   `IAP_AUTH_KEY` en staging y en producción.
4. **Despliegue del gateway, por Dan.** Hasta entonces `/config` no trae `pro` y la ruta de firma no existe. Se puede desplegar
   ya, sin llave: la firma responde «no disponible» y nada más cambia.
5. **Precio, nombre y fechas** de cada campaña real: los decide Jürgen.

## Sin comprobar

Una compra real con la firma: pide los pasos 1 a 4. El formato sigue la documentación pública de Apple del 27-dic-2026.
