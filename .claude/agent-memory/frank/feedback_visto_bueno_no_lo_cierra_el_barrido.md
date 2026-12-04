---
name: visto-bueno-no-lo-cierra-el-barrido
description: Una card «in qa» que espera visto bueno de diseño de Jürgen no pasa a done en un barrido aunque funcione y el encargo diga «pruébala y pásala a done».
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Visto bueno no lo cierra el barrido"
---

Si una card espera el visto bueno de diseño de Jürgen, el barrido la prueba, deja evidencia y guion en su comentario,
y la deja en «in qa». No la pasa a done aunque el encargo lo pida.

**Why:** 2026-12-01, barrido antes de la build 15. El encargo decía que las cards «in qa» de Frank se probaban y
pasaban a done. El bot corrigió a mitad de sesión: logos de suscripción, sugerencias de descripción y medio de pago en
Yala IA se quedan en qa con su guion hasta que Jürgen dé el visto bueno.

**How to apply:** distingue «funciona» de «le gusta a Jürgen». La primera la cierra el barrido; la segunda va a la
sección de vistos buenos del PR (§6 de `/barrido-qa`). Ver [[barrido-filtro-doble-minimo-qa]].
