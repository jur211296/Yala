---
id: 2026-12-03-legal-y-privacidad-2-3-1
status: qa
priority: high
area: legal, privacidad, web, Apple Pay
created: 2026-12-03
updated: 2026-12-03
source: encargo legal-y-privacidad-2-3-1 (lote L17 del roadmap 2.4 + card del manifiesto de privacidad)
---
# Legal en nl, pl, ja y zh con la política de 2.3.1, manifiesto al día y Apple Pay sin el permiso de IA

## Qué cambia para quien usa Yala

- **Apple Pay con Pro ya no manda nada a la IA sin el permiso de IA.** Hasta ahora, con Pro, un pago de Apple Pay al que
  le faltaba cuenta o categoría enviaba importe, comercio y el nombre de la tarjeta en Wallet a OpenAI aunque la persona
  no hubiera aceptado el permiso. Ahora, sin el permiso aceptado en su texto vigente, el gasto llega a la Bandeja como lo
  leyó el teléfono. Con el permiso, igual que antes.
- **Privacidad y términos en neerlandés, polaco, japonés y chino** dentro de 2.3.1 (salían solo de 1.0), con el texto de
  2.3 completo, «Comercios en común» incluido, y el envío de Apple Pay descrito en los 11 idiomas de la web.
- **La app abre la página legal de su idioma** en nl, pl, ja, zh-Hans y pt-PT (antes, las cuatro primeras abrían la
  inglesa y pt-PT la brasileña).
- **La invitación de yala-app.pe sale en chino** a quien tiene el navegador en chino simplificado (antes, en español).
- **El manifiesto de privacidad** declara correos (reenvío del correo del banco), datos de fallos y de rendimiento, como
  la etiqueta de App Store.
- **La política y los términos describen la Bandeja con IA** (decisión de Jürgen, 3-dic, opción A): para proponer
  nombre, categoría, cuenta o un pago planificado, Yala envía comercio, importe, fecha, medio de pago, los nombres de
  subcategorías y cuentas y los planificados de esos días, **solo con el permiso de IA aceptado**; sin él, nada sale del
  teléfono. El cambio de código de la Bandeja (que hoy no mira el permiso) **no va aquí**: lo pone la sesión que destraba
  su PR. Hasta que ese PR entre, la Bandeja con IA no está en 2.3.1, así que la política no promete nada que la app
  incumpla.

## Qué se tocó

- `Yala/App/Logic/AvisoBancoIA/ApplePayIASugerencia.swift` y `AvisoBancoIALogica.applePayPideIA`: el permiso de IA
  (`AIConsentRevision.hasCurrentProcessingConsent`) se mira al lanzar y otra vez antes de llamar.
- `Yala/Utils/AppConstants.swift` (`webLocalePath`).
- `Yala/Resources/PrivacyInfo.xcprivacy` (+ `EmailsOrTextMessages`, `CrashData`, `PerformanceData`); el del widget no
  cambia: no recoge nada.
- Web: merge de `origin/1.0` (páginas de nl, pl, ja, zh-Hans y pt-PT, textos legales de 2.3 en 11 idiomas);
  `detectLanguage` con el chino; en privacidad, una viñeta de Apple Pay y otra de la Bandeja con IA; en términos, una
  frase sobre las propuestas de Yala IA y el permiso. 11 idiomas de la web, que cubren los 16 de la app.
- Tests: `YalaTests/LegalPrivacidad/` (Apple Pay sin permiso, manifiesto), `EnlacesLegalesPorIdiomaTests`,
  `gateway/test/web-detect-language.test.ts`.

## Device-QA (iPhone 14, Yala Dev, con una tarjeta real en Wallet)

Lo único que el simulador no da: qué texto entrega «Tarjeta» de Wallet en el atajo real, y que sin permiso no sale nada.

1. Yala Dev en el iPhone 14 con Pro (toggle de desarrollo). Ajustes › «Privacidad y datos IA»: apaga el permiso de
   voz y foto.
2. Ten conectado el atajo de Apple Pay con la variable «Tarjeta» (Ajustes › Tutoriales › «Registrar con Apple Pay»).
3. Paga algo pequeño con Apple Pay en un comercio que Yala no conozca (sin historial). Esperado: el borrador llega a la
   Bandeja sin la marca «Sugerido por Yala IA».
4. Enciende el permiso y repite el pago. Esperado: el borrador puede traer cuenta o categoría con la marca.
5. Anota qué nombre de tarjeta aparece (Editar cuenta › «Añadir regla» › «Paga con Apple Pay» lo propone).

Contraste desde la Mac (lo hace la sesión de QA, no Jürgen): `wrangler tail` del gateway de staging durante los dos
pagos; en el primero no debe haber ninguna petición `text.parse`, en el segundo una.
