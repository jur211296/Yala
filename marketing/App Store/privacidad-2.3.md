# App Privacy y textos legales — 2.3 (propuesta, 30-nov-2026)

Contrastado con `origin/2.3` del 30-nov. **Pendiente del visto bueno de Jürgen**; la web y la app son de Frank, la
carga en App Store Connect la hace Dan.

## App Privacy: cómo debe quedar

Publicado hoy (página pública de la tienda): vinculados Compras, Información financiera, Contacto, Contenido del
usuario, Identificadores; no vinculados Uso y Diagnóstico; sin rastreo.

| Categoría | Debe quedar | Por qué |
|---|---|---|
| Contenido del usuario | **+ Correos o mensajes de texto**, Fotos, Audio, Otro · vinculado · funcionalidad | Correo del banco: `gateway/src/mail/email.ts` → OpenAI (`read.ts`, `gpt-6-luna`); lo extraído vive hasta 30 días |
| Diagnóstico | Datos de fallos, Rendimiento, Otros · no vinculado | Sentry con bloqueos y memoria, sin PII (`Yala/Services/ErrorReporting/ErrorReportingService.swift`) |
| Resto | Sin cambio | Compartido guarda solo el nombre escrito a mano: no hace falta «Contactos» |

Para Frank: el manifiesto `Yala/Resources/PrivacyInfo.xcprivacy` no trae `EmailsOrTextMessages`, `CrashData` ni
`PerformanceData`. La IA que conecta la persona (Anthropic, OpenAI, xAI) no va en la etiqueta; sí en la política.

## Política y términos (`Web/src/i18n/translations.ts`)

- Privacidad: sección nueva «Conecta tu IA» (qué lee, borradores que se confirman, no cambia ni borra ni ve grupos,
  condiciones de esa empresa, conexión 30 días sin uso / 90 máx.); correo del banco con los nombres de cuentas y
  subcategorías (90 días) y el aviso con monto y comercio; Grupos → Compartido con personas que no usan Yala; Yala IA
  con nube lee movimientos de cualquier fecha; Dividir una boleta; proveedores Sentry y Cloudflare; quitar «contador
  de correos de prueba»; matizar «Sin conexión bancaria».
- Términos: servicio con correo del banco, persona, boleta y Tu IA; el correo se lee al llegar; responsabilidad por
  nombres y enlaces; cláusula de lecturas automáticas; correo del banco, Compartido y Tu IA gratis. de, fr, it y pt
  tienen los términos resumidos y desfasados frente al español.
- nl, pl, ja y zh-Hans: la web no tiene esas páginas y la app (`Yala/Utils/AppConstants.swift`) cae a `/en/`.
  Decisión de Jürgen: crearlas o dejarlas en inglés.

## Direcciones de la ficha

- es-ES: URL de marketing vacía → `https://yala-app.pe`.
- nl, pl, ja, zh-Hans: privacidad, marketing y soporte en `/en/` hasta que exista su página.
