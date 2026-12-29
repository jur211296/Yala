# Contrato del servidor de ofertas de Yala Pro

Para la pieza de la app (YAL-42). Lo sirve el gateway desde YAL-786: `gateway/src/ofertasPro/`. Nada de esto está
desplegado hasta que Dan lo haga, y de fábrica no hay ninguna campaña.

## Qué hace la app, en orden

1. Lee `pro.campaigns` de `GET /config`.
2. Elige la primera campaña de la lista que le toque a la persona hoy (público, fechas, producto y momento).
3. Pinta la banda con el título de la campaña y la fecha límite. **Los precios salen de StoreKit**, nunca de la campaña.
4. Al tocar comprar, pide la firma a `POST /v1/pro/offer-signature`.
5. Compra con `product.purchase(options: Product.PurchaseOption.promotionalOffer(offerId, compactJWS: jws))`.

Sin campañas, o si algo falla, la app se queda como hoy.

## `GET /config` → `pro.campaigns`

Público, sin sesión, con caché de 300 s. La clave `pro` es nueva: contra un gateway sin desplegar no viene, y la app lo
trata como lista vacía.

```json
{
  "pro": {
    "campaigns": [
      {
        "id": "ejemplo-ano-nuevo",
        "title": { "es": "Oferta de Año Nuevo", "en": "New Year offer" },
        "productId": "com.yala.pro.yearly",
        "offerId": "ejemplo.anual.primer.ano",
        "audience": ["hadPro", "hasPro"],
        "moments": ["proPage", "panelNotice"],
        "startsOn": "2026-12-28",
        "endsOn": "2027-01-06",
        "frequencyCap": { "maxTimes": 1, "perDays": 3 }
      }
    ]
  }
}
```

Es un ejemplo: ni el nombre, ni las fechas, ni la oferta están decididos.

| Campo | Qué es |
|---|---|
| `id` | Identificador de la campaña. Letras, números, `.`, `_` y `-`; hasta 64. Se manda al pedir la firma y es la clave del contador de veces vistas. |
| `title` | Título por idioma, con los códigos de `Yala/Resources/*.lproj`. `es` y `en` vienen siempre. La app busca el idioma exacto, luego su base (`es-AR` → `es`) y al final `en`. |
| `productId` | `com.yala.pro.yearly` o `com.yala.pro.monthly`. |
| `offerId` | Identificador de la oferta promocional en App Store Connect. |
| `audience` | Una o dos de `hadPro` (estuvo y ya no) y `hasPro` (lo está hoy). |
| `moments` | Una o dos de `proPage` (banda de la página de Yala Pro) y `panelNotice` (aviso de Pro del Panel). |
| `startsOn`, `endsOn` | Primer y último día, `AAAA-MM-DD`, los dos incluidos. |
| `frequencyCap` | Como mucho `maxTimes` veces cada `perDays` días, por persona y campaña. |

**Público.**
- No existe un valor para quien nunca tuvo Pro, y el servidor descarta entera una campaña que lo intente. Esa persona ve
  solo el mes gratis de hoy.
- La señal es StoreKit en este Apple ID (`Transaction.all` y el estado de la suscripción), no la cuenta de Yala: quien es
  Pro por su cuenta, en un teléfono con otro Apple ID, no tiene transacción que firmar.
- A quien ya tiene el `productId` de la campaña no se le enseña.

**Fechas.**
- Son días del calendario de cada persona, en gregoriano: vale si `startsOn <= hoy <= endsOn`. «Hasta el 6 de enero» es
  cierto en cualquier país, y la fecha se pinta tal cual, sin convertir husos.
- `/config` trae cada campaña desde 24 h antes de que sea `startsOn` en UTC+14, porque la app lo relee como mucho cada
  6 h. La app no la enseña antes de `startsOn` y quita la suya al pasar `endsOn`, aunque la copia guardada la siga trayendo.

**Tope de frecuencia.** Lo cuenta la app; el servidor no guarda quién vio qué. Propuesta para construirlo: cuenta para
`panelNotice`, que aparece solo. La banda de `proPage` se ve siempre, porque la persona entró a esa página.

## `POST /v1/pro/offer-signature`

**Sesión:** `Authorization: Bearer <sesión de App Attest>`, la misma de la IA y los tipos de cambio. No pide cuenta de Yala.
Se exige en staging y en producción.

**Límite:** 6 por minuto y 30 al día por teléfono, en los dos entornos.

```json
{ "campaignId": "ejemplo-ano-nuevo", "transactionId": "2000000123456789" }
```

`transactionId` es el `Transaction.id` de cualquier compra de Pro de esa persona, como texto y solo con dígitos. Es
obligatorio aquí aunque Apple lo dé por opcional: ata la firma a esa persona.

**200** (`cache-control: no-store`):

```json
{
  "campaignId": "ejemplo-ano-nuevo",
  "productId": "com.yala.pro.yearly",
  "offerId": "ejemplo.anual.primer.ano",
  "jws": "eyJhbGciOiJFUzI1NiIs…"
}
```

- El producto y la oferta los pone la campaña. Si no coinciden con los que la app está enseñando, su copia de `/config` es
  vieja: no compra, relee `/config` y vuelve a pintar.
- La firma se pide al tocar comprar y se usa una sola vez. Apple la caduca a partir de la hora en que se emitió.

**Errores**, en el sobre de siempre (`{"error":{"type","code","message","param"}}`):

| Estado | `type` | `code` | Qué hace la app |
|---|---|---|---|
| 401 | `yala_attest_required` · `yala_attest_invalid` | igual que `type` | Renueva la sesión de App Attest y reintenta una vez. |
| 400 | `yala_bad_request` | igual | Error de la app: no reintenta. |
| 403 | `yala_feature_off` | `pro_campaign_not_active` | La campaña terminó, no empezó o no existe: quita la banda. No reintenta. |
| 429 | `yala_quota_burst` · `yala_quota_daily` | igual que `type` | Pide probar más tarde. |
| 503 | `yala_unavailable` | `pro_offers_not_configured` | Falta la llave o está mal: quita la banda y deja la compra normal. |
| 500 · 503 | `yala_unavailable` | `yala_unavailable` | Fallo pasajero: se puede reintentar. |

## La firma

JWS compacto ES256 según «Generating JWS to sign App Store requests» de Apple (leído el 27-dic-2026). Lleva `iss`, `iat`,
`aud: "promotional-offer"`, `bid`, `nonce`, `productId`, `offerIdentifier` y `transactionId`. **Sin `exp`**: Apple rechaza
la petición si lo lleva. `bid` es el bundle del entorno: `com.jurgenschmidt.yala.dev` en staging y `com.jurgenschmidt.yala` en
producción.

Quien decide si a la persona le corresponde la oferta es Apple, al comprar. El servidor no comprueba que `transactionId` sea
suyo.

**Sin probar:** una compra real con esta firma. Pide la llave y una oferta creada en App Store Connect.

## Configuración

| Nombre | Dónde | Qué es |
|---|---|---|
| `PRO_OFFER_CAMPAIGNS` | `gateway/wrangler.toml`, en los dos entornos | La lista JSON de campañas. De fábrica, `'[]'`. |
| `IAP_KEY_ID` | `gateway/wrangler.toml` | Key ID de la llave de compras dentro de la app. No es secreto. |
| `IAP_ISSUER_ID` | `gateway/wrangler.toml` | Issuer ID de la misma página. No es secreto. |
| `IAP_AUTH_KEY` | secreto de Cloudflare | El `.p8` de esa llave. Nunca en el repo. |

**Publicar una campaña:** editar `PRO_OFFER_CAMPAIGNS` en el entorno, correr las pruebas y desplegar.

- Una campaña con un campo mal se descarta entera, sin tocar a las demás, y queda en el log como `[pro-offers] descartadas`.
  `gateway/test/ofertas-pro.test.ts` lo caza antes del despliegue.
- Esa prueba fija también la lista vacía de fábrica: publicar una campaña la rompe a propósito y se cambia en el mismo commit.
- La variable admite 5 KB (límite de Cloudflare): caben unas cinco campañas con el título en los 16 idiomas.
- Desplegarla no la hace pública hasta 24 h antes de que sea `startsOn` en UTC+14. Desde ahí, `/config` la enseña a cualquiera.
- Retirarla antes de tiempo corta la firma al instante. La banda se va cuando la app relee `/config` o pide la firma.
