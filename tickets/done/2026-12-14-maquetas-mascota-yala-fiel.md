---
id: 2026-12-14-maquetas-mascota-yala-fiel
status: done
priority: medium
area: design-system
created: 2026-12-14
updated: 2026-12-14
source: Encargo «Maquetas finales de la mascota Yala IA sobre pantallas fieles a la app (tercera vuelta, sin código)», card YAL-443 (https://linear.app/yala-pe/issue/YAL-443/mascota-maquetas-finales-con-pantallas-fieles-a-la-app-tercera-vuelta).
---
# Maquetas de Yala IA, tercera vuelta: sobre las pantallas de verdad

Card: [YAL-443](https://linear.app/yala-pe/issue/YAL-443/mascota-maquetas-finales-con-pantallas-fieles-a-la-app-tercera-vuelta).
Sigue en [YAL-439](https://linear.app/yala-pe/issue/YAL-439) (`tickets/backlog/2026-12-14-mascota-yala-construir.md`),
que ya lleva todo lo decidido y espera solo 6, 9, 21, 22 y el encabezado de la Bandeja.

## Qué se entregó

- Artifact público: https://claude.ai/artifact/7Ebaw92WUB72NWhW5QMWcg. Fuente en
  `docs/propuestas/2026-12-14-mascota-yala-fiel/` (`fuente/build.py` genera `index.html`).
- Los 28 lugares, cada uno con la captura real de hoy al lado y su estado final en un mapa al principio: 18 aceptados
  tal cual, 5 con el ajuste aplicado (3, 4, 10, 11, 27), 4 por elegir (6, 9, 21, 22) y 1 para después (28).
- Nada se tapa con bloques: lo que cambia se pinta con el propio fondo de la captura, con trozos de la misma captura
  movidos y con piezas medidas en ella (colores, tamaños de letra, márgenes).
- Encabezado compacto de la Bandeja: tres variantes con la altura del primer registro medida (hoy 479 pt; A 356, B 294,
  C 235). Recomendada B. Las dos variantes del 6 van encima de B.
- Punto 9: tres formas más chicas para los botones del chat y la mascota pequeña a la izquierda de la burbuja.
  Recomendada A. Punto 21: tres propuestas metidas en la estructura real; recomendada B, y el 22 dibujado para esa B.
- Trece referencias nuevas de Inspicado con enlace y copia local (`referencias/`), y las animaciones de los 18 estados
  que usan estas pantallas, con «Reducir movimiento».
- Verificado en Chromium a 390 y 1280 px, en claro y en oscuro, sin errores de consola.

## Saltado o asumido sin preguntar

- **Capturas reusadas de la segunda vuelta, no rehechas.** Las 24 de `docs/propuestas/2026-12-14-mascota-yala-lugares/img/`
  son capturas reales de Yala Dev (simulador, build 2.4, tema de fábrica). Se copiaron. Rehacerlas falló: tras borrar el
  simulador, todo lanzamiento con `-uitest-skip-onboarding` y semilla se quedaba en la vitrina de entrada («Entrar con
  iCloud privado») y no se aisló la causa dentro del presupuesto de pruebas de interfaz.
- **Tema de fábrica (Liquid Glass, oscuro), no claro.** La segunda vuelta también lo era; lo que Jürgen no reconocía eran
  las pantallas dibujadas y los rectángulos que tapaban la captura.
- **Dibujadas, y dicho en cada una:** el diálogo de permiso de iOS (3), la guía de avisos de banco (4), el aviso push (26),
  las Live Activities de Bandeja y registros (27), el widget (28) y Ajustes › Yala IA (25), que todavía no existe.
- `capturas/2026-12-14-mascota-yala-fiel/` no lleva nada: las capturas que salieron eran de la vitrina de entrada.

## Decidido sin consultar

- Recomendadas: Bandeja B, 6 A, 9 A, 21 B. El porqué de cada una está en el artifact.
- El 22 se marca «por elegir» con «se ve bien / ajustar», porque depende de lo que gane en el 21.
- En el 10 se quitaron también las chispas sobre cada tarjeta propuesta; queda solo el avatar del 9.

## Lección

- **Una captura con `-uitest-seed realista` muestra la vitrina de entrada ~30 s mientras siembra, y tras un
  `simctl erase` puede no salir nunca de ella.** Antes de montar una tanda de capturas, mira si ya existen capturas
  reales de esas pantallas en una vuelta anterior: copiarlas costó un minuto; perseguir la vitrina, media hora.
- La nota de cierre va en `tickets/done/` con el prefijo «maquetas-», distinto del ticket de construcción en backlog.
