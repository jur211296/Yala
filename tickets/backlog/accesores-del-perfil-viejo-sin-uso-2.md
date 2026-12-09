---
id: accesores-del-perfil-viejo-sin-uso-2
status: backlog
area: l10n
priority: low
created: 2026-12-07
updated: 2026-12-07
source: encargo 2026-12-07-pulido-2-3-1
---

# Ocho accesores más del perfil viejo siguen sin uso

## Qué pasa

El lote de pulido de 2.3.1 borró los siete textos del perfil viejo que pedía el encargo (`minChars`,
`maxChars`, `allowedChars`, `aliasAvailable`, `choosePhoto`, `chooseIcon`, `removeAvatar`). Al medir aparecieron
otros accesores de `L10n.Profile` sin ningún uso en `Yala/`:

`addPhoto`, `changePhoto`, `aliasPlaceholder`, `aliasHelper`, `aliasFutureNote`, `privacyDesc`, `proMember`,
`editAvatar`.

Antes de borrar sus claves de los 16 `Localizable.strings`, hay que comprobar que la clave no la lea otro
accesor u otro target (widgets, Share) con el mismo nombre: con `privacyDesc` solo sobra el accesor.

## Cómo se mide

`grep -rn "Profile\.<nombre>\b" Yala YalaWidgets YalaShare` sin resultados fuera de `L10n.swift`.
