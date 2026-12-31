---
name: captura-completa-remonta-la-web
description: En el arnés de capturas de Yala web, la captura de página completa cambia el tamaño de la ventana y remonta el detalle; borra avisos y «Deshacer»
metadata:
  type: feedback
  titulo: La captura completa remonta la web
  indice: simulador-y-capturas
---

Para un aviso, un «Deshacer» o cualquier estado que viva en la pantalla, captura el alto fijo (`alto=1000`), no `completa=True`.

**Why:** el 30-dic-2026 (YAL-880) la captura completa mostró «Saldar todo» sin su aviso y parecía un fallo del código. Con alto fijo, el aviso salía.

**How to apply:** si un aviso no sale en una captura completa, repite con alto fijo antes de tocar el código.
