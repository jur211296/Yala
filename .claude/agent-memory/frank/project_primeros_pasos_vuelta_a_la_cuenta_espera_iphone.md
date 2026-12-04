---
name: primeros-pasos-vuelta-a-la-cuenta-espera-iphone
description: 30-nov-2026 — la card de Primeros pasos al volver a una cuenta quedó en «in qa» esperando dos inicios de sesión reales en el iPhone 14 (build 14); la capa A va a 2.4.
metadata:
  type: project
  indice: estado-del-trabajo
  titulo: "Vuelta a la cuenta espera iPhone"
---

La card «Primeros pasos vuelve a empezar al volver a entrar a una cuenta» quedó en «in qa», asignada a Jürgen: el arreglo
(capa B, la re-entrada retira el marcador de instalación nueva) solo se confirma con dos inicios de sesión reales a la
misma cuenta de la nube, que el simulador no puede hacer.

**Why:** el simulador no tiene sesión de nube; la prueba unitaria imita el borrado del cierre de sesión, no el camino real
de adopción.

**How to apply:** si Jürgen dice que en la build 14 el mazo vuelve a salir, mirar primero si su entrada pasó por
`completeOnboardingAsRestoreSkip` (re-entrada) o por el alta (`.freshInstall`): la capa B solo actúa en la primera. La
capa A (guardar «completado» en la cuenta) tiene su card en 2.4, con la pregunta de si sigue haciendo falta.
Relacionado: [[qa-en-yala-dev-antes-que-prod]].
