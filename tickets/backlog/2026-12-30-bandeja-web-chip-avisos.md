---
id: 2026-12-30-bandeja-web-chip-avisos
status: backlog
priority: low
area: "web, inbox, notificaciones"
created: 2026-12-30
updated: 2026-12-30
source: BAN-20 de la auditoría de paridad (YAL-877). La franja «Por vencer» ya está hecha; esto es lo que quedó.
toca:
  - Yala/App/Views/Inbox/InboxView.swift
  - webapp/src/client/app/Bandeja.tsx
---
# El chip «Avisos» de la Bandeja, también en la web

**Qué gana la persona.** Ver en el navegador lo que Yala le avisó en los últimos 30 días, como en el iPhone.

**Por qué no está.** El historial de avisos vive solo en el teléfono. Para enseñarlo en la web hay que subirlo a la nube, y son textos con montos y nombres.

## Decisión pendiente de Jürgen

- **A (recomendada):** no subirlo. La web ya enseña «Por vencer», que es lo que pide hacer algo.
- **B:** subir solo el tipo, la fecha y el enlace, y que la web escriba el texto. Pide SQL y tocar la política de privacidad.
- **C:** subir el texto completo. Pide lo mismo y guarda más datos.

## Cómo se sabe que está listo

Con B o C, un aviso de presupuesto recibido en el iPhone aparece en la web el mismo día, y se borra al vaciar los datos. Con A, se cierra este ticket.
