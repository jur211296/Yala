---
id: 2026-11-29-textos-sin-uso-cupo-correo-banco
status: backlog
priority: low
area: "l10n, bank-email"
created: 2026-11-29
updated: 2026-11-30
source: "encargo 2026-11-29-correo-banco-gratis-y-pro-no-reconocido (correo del banco gratis y sin cupo, decisión de Jürgen del 29-nov)"
---

# Textos sin uso del cupo del correo del banco

Desde el 29-nov-2026 el correo del banco es gratis y sin límite para todos. La app ya no lee estas claves (sin accesor
en `Yala/Utils/L10n+BankEmail.swift`; lo fija `YalaTests/CorreoBancoGratis/CorreoBancoGratisTests.swift`), pero siguen en
`Localizable.strings` porque ese encargo no podía tocarlo (otras sesiones lo tenían abierto).

## Qué borrar

Las cinco claves, en los **16** `Yala/Resources/<idioma>.lproj/Localizable.strings` (medido: están en los 16):

| Clave | Texto en español |
|---|---|
| `bankEmail.seePro` | «Ver Yala Pro» |
| `bankEmail.proLine` | «Con Yala Pro se leen todos tus avisos.» |
| `bankEmail.trialExhausted` | «Ya usaste tus correos de prueba. Con Yala Pro se leen todos.» |
| `bankEmail.skipped` | «Correos que llegaron sin leerse: %d.» |
| `bankEmail.trialUsed` | «Correos de prueba usados: %1$d de %2$d.» |

Al borrarlas, correr la batería de paridad (`/l10n-check`): las cinco tienen que irse de los 16 a la vez.

## Menciones del correo como cosa de Pro fuera de ese encargo

- `Web/src/i18n/translations.ts`, `privacyRetentionText` (español, línea ~226): «tu dirección de reenvío, **el contador de
  correos de prueba** y una huella de cada aviso». El contador ya no se escribe; la frase debería quedar «tu dirección de
  reenvío y una huella de cada aviso». Inglés (línea ~610): «the trial email counter». Es la política de privacidad: un
  cambio en `Web/` que deba verse ya es un hotfix sobre `1.0` (`docs/FLUJO-RAMAS-Y-HOTFIX.md`); las columnas siguen en la
  base (sin datos nuevos), así que no es urgente.
- ~~`Yala/App/Services/BankEmailDraftService.swift:180`, comentario: «solo llega con Pro o el cupo de prueba».~~ Corregido
  el 30-nov-2026 (pulido 2.3), junto con el de `AvisoBancoIALogica.swift` y otro del mismo fichero («con Pro, lo que
  propuso la IA»). Las claves de `Localizable.strings` siguen pendientes.

Ninguna lista de beneficios Pro (paywall, «Yala Pro», oferta de primeros pasos, web) presentaba el correo como beneficio Pro:
revisado el 29-nov (`FeatureGateService.ProFeature`, `OfertaProBeneficios*`, `PulidoPrimerosPasosPaywall`, `Novedades23`,
`Web/src/pages`).
