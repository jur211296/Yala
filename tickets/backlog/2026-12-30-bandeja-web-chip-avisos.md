---
id: 2026-12-30-bandeja-web-chip-avisos
status: backlog
priority: low
area: "web, inbox, notificaciones"
created: 2026-12-30
updated: 2026-12-31
source: BAN-20 de la auditoría de paridad (YAL-877). La franja «Por vencer» ya está hecha; esto es lo que quedó.
toca:
  - Yala/App/Views/Inbox/InboxView.swift
  - webapp/src/client/app/Bandeja.tsx
---
# El chip «Avisos» de la Bandeja, también en la web

**Qué gana la persona.** Ver en el navegador lo que Yala le avisó en los últimos 30 días, como en el iPhone.

**Por qué no está.** El historial de avisos vive solo en el teléfono. Para enseñarlo en la web hay que subirlo a la nube, y son textos con montos y nombres.

## Decisión de Jürgen (30-dic-2026)

**Por ahora la web muestra solo «Por vencer».** Los avisos llegarán a la web más adelante, y este ticket queda aparte
para ese trabajo futuro. No se implementa ni se encola hasta que él lo pida.

## Cuando se retome

Hay que elegir qué se sube a la nube. Las dos opciones piden SQL y revisar la política de privacidad:

- **Solo el tipo, la fecha y el enlace**, y la web escribe el texto. Guarda menos datos.
- **El texto completo**, con sus montos y nombres.

## Cómo se sabe que está listo

Un aviso de presupuesto recibido en el iPhone aparece en la web el mismo día, y se borra al vaciar los datos.
