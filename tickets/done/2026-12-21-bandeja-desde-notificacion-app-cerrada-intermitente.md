---
id: 2026-12-21-bandeja-desde-notificacion-app-cerrada-intermitente
status: done
priority: low
area: bank-email-forwarding
created: 2026-12-21
updated: 2026-12-28
source: gate de la sesión que destrabó el conflicto del PR «una sola notificación por gasto con Apple Pay y correo» (21-dic-2026)
---
# `BandejaDesdeNotificacionUITests`, caso «con la app cerrada», cae a veces por tiempo

Medido el 21-dic-2026 en la Mini (iPhone 17 Pro, scheme `Yala Dev`):

- Caso `test_conLaAppCerrada_buscaElMovimiento_yLoResaltaCuandoLlega`, aserto en
  `YalaUITests/BandejaDesdeNotificacion/BandejaDesdeNotificacionUITests.swift:52` («Con el borrador sin llegar, la
  Bandeja no dijo que lo está buscando (vacía en silencio)»).
- Con la rama del PR: 2 rojos (~47 y ~52 s, las dos primeras corridas tras compilar), luego 3 verdes seguidos
  (14–16 s, uno de ellos con la clase entera). Sobre `origin/2.4` sin el PR: 1 verde (18 s).
- Centinela del simulador limpio en todas: nadie corrió encima.
- La sesión que abrió ese PR ya lo vio una vez (47 s esperando) y pasó después.

Inferido, sin medir: el primer arranque en frío de la app tras instalar un binario nuevo tarda más de lo que el caso
espera para ver el estado «buscando», y cuando aparece ya llegó el borrador o no se pintó a tiempo.

Qué hacer: que el caso espere el estado «buscando» con el mismo techo que usa para el resaltado, o que fije el
borrador sin llegar hasta haberlo leído; si no, a `qa/cuarentena.json` con dueño y fecha.

## Resuelto (2026-12-28, lote YAL-789)

El borrador fingido llega a los 16 s, no a los 4, y el resaltado se espera 40 s, el mismo techo que «Buscando…». Los dos
casos, verdes en tres rondas con la app recién instalada en cada una. El rojo original no se reprodujo.
