---
id: 2026-12-31-bandeja-enlace-a-tu-ia-y-ayuda-sin-mascota
status: backlog
priority: low
area: "web, inbox, l10n"
created: 2026-12-31
updated: 2026-12-31
source: Lo que quedó de «Cambiar el título y los textos restantes de la Bandeja» (YAL-938).
toca:
  - webapp/src/client/app/ConectaIA.tsx
  - Yala/Resources/*.lproj/Localizable.strings
---
# Bandeja: enlazar «Conecta tu IA» con «Tu IA» y nombrar el correo sin la mascota

1. **Web.** La tarjeta «Conecta tu IA» de la Bandeja vacía, o su hoja, debe enlazar a Ajustes › «Tu IA», donde se ven y se
   desconectan las IA. Esa pantalla llega con el PR 1832 (YAL-884), que al 31-dic-2026 seguía abierto y no trae el enlace.
   No empezar hasta que entre en `2.4`.
2. **iPhone, con la mascota apagada.** El texto de ayuda de la Bandeja (`inbox.explainer`) dice «voz, fotos, Apple Pay, pagos
   que vencen» y no nombra el correo. El globo de la Gota ya lo nombra. Cambiarlo en los 16 idiomas.

## Cómo se sabe que está listo

Desde la tarjeta se llega a «Tu IA» con un clic, y el texto de ayuda sin mascota nombra el correo.
