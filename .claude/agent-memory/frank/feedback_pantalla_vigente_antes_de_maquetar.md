---
name: feedback-pantalla-vigente-antes-de-maquetar
description: Antes de dibujar el «hoy» de una pantalla, sigue quién la presenta en origin/2.4 y mira la fecha de la captura; Jürgen cortó una maqueta porque el onboarding era el viejo
metadata:
  type: feedback
  titulo: El «hoy» de una maqueta es la pantalla vigente
  indice: raiz
---

El «hoy» de una maqueta sale de la pantalla que se abre hoy, no de la primera captura que aparezca en `entregas/`.

**Why:** el 22-dic-2026 Jürgen interrumpió («ese onboarding que miraste creo que es antiguo») al verme mirar capturas de noviembre del
`OnboardingView` de siete pasos. La bienvenida vigente es `WelcomeConversationView`; el viejo solo queda en un caso raro.

**How to apply:** antes de dibujar, busca quién monta la vista (`grep "NombreVista("`), el último commit que la tocó y una captura
posterior a ese commit. Dilo en la entrega. Con él en vivo funciona mejor mostrar «hoy» y propuesta lado a lado, con toques reales.
