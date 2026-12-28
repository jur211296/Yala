---
name: juzgar-una-animacion-con-build-optimizada
description: Para juzgar una animación en el simulador compila la app con -O solo en su target; en Debug el cálculo se come el recorrido y ajustas tiempos que no existen en el teléfono
metadata:
  type: feedback
  indice: simulador-y-capturas
  titulo: "Una animación se juzga con la app optimizada"
---

En Debug el cálculo del hilo principal tarda varias veces más y se traga justo los fotogramas de la animación. El
2026-12-28 (YAL-790) la cascada del Panel y las cifras que ruedan parecían rotas en Debug y se veían bien optimizadas.

**Why:** ajustar tiempos sobre Debug lleva a alargar o apagar movimientos que en el teléfono ya van bien.

**How to apply:**
- `-O` global falla (`xctest-dynamic-overlay` no compila). Va solo al target de la app con un xcconfig:
  `OPT_Yala = -O` y `SWIFT_OPTIMIZATION_LEVEL = $(OPT_$(TARGET_NAME):default=-Onone)`, y `XCODE_XCCONFIG_FILE=<ruta>`
  delante de `xcodebuild`, con su propio DerivedData (~7 GB; bórralo al cerrar).
- Mira la grabación cuadro a cuadro a 60 por segundo, no a ojo.
- Reducir movimiento se cambia con `simctl spawn <udid> defaults write com.apple.Accessibility ReduceMotionEnabled
  -bool true`, y se relanza la app. Déjalo en `false` al terminar.
- Un interruptor no se mueve con `axe tap`: `axe touch -x -y --down --up --delay 0.1` en su centro.

Relacionado: [[el-video-del-simulador-salta-pantallas-cortas]], [[conducir-simulador-con-axe]].
