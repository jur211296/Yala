---
name: el-texto-capturado-manda-sobre-el-resumen
description: En un encargo de «ronda fiel», contrasta cada punto con el texto capturado de Jürgen (decisiones.py pendientes) antes de cerrar; el resumen del encargo puede perder matices como «toggle dentro para las IA» o «código QR»
metadata:
  type: feedback
  indice: raiz
  titulo: "El texto capturado manda sobre el resumen"
---

Maquetas 2.4 de Integraciones, segunda ronda (2026-12-08). El encargo resumía «el interruptor va dentro» y «lectura de
códigos»; la decisión capturada de Jürgen (`t2316u`) decía «toggle dentro para las IA» y «código QR». Mi primera
versión dejaba las IA sin interruptor y el QR sin dibujar, y solo lo vi al mirar el lote de decisiones antes del commit.

**Why:** Jürgen pidió una ronda «fiel a lo que pedí»; el encargo lo redacta un bot que resume y puede aplanar matices.
**How to apply:** al empezar un encargo de diseño que dice «fiel», corre `python3 ~/.claude/scripts/decisiones.py
pendientes --proyecto Yala` y usa su texto literal como checklist, no solo el del encargo. Si un punto suyo choca con
la plataforma (un QR que la computadora no puede leer), dibújalo igual como opción y explica el límite en «Elegir».
Relacionado: [[la-condicion-del-encargo-puede-no-ser-suya]].
