---
id: 2026-12-30-web-vaciar-datos
status: backlog
priority: medium
area: "web, settings, groups"
created: 2026-12-30
updated: 2026-12-30
source: Continuación de AJU-06 (YAL-859). El ticket original dejaba «vaciar datos, después».
toca:
  - Yala/App/Views/Settings/UserDataResetView.swift
  - webapp/src/client/app/CuentaYala.tsx
  - webapp/src/worker/app.ts
---
# Vaciar tus datos desde la web

**Qué gana la persona.** Empezar de cero sin abrir el iPhone y sin perder su cuenta. Eliminar la cuenta ya se puede desde la web.

## Por qué no entró con YAL-859

Al vaciar desde el iPhone, la app vuelve a poner en lo personal los registros que vienen de tus grupos. Si el vaciado sale de la web,
ningún aparato hace ese paso, y esos registros se perderían de tu Panel y tus Estadísticas.

## Qué hay que resolver

1. Quién vuelve a poner los registros de grupos: el iPhone cuando ve que la nube se vació, o el servidor en la misma operación.
2. Qué hace un iPhone que tiene cambios sin subir cuando la web vacía.
3. La copia antes de vaciar, que el iPhone ofrece: en la web puede ser «Exportar datos».

## Cómo se sabe que está listo

Vaciar desde la web y desde el iPhone deja la cuenta igual, con los registros de grupos en su sitio, y una prueba lo fija.
