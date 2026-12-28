---
id: 2026-12-27-lote-pruebas-y-gate-pendientes
status: done
priority: medium
area: "testing, ci"
created: 2026-12-27
updated: 2026-12-28
card: "YAL-789, YAL-462"
source: "Encargo 2026-12-27-lote-pruebas-y-gate-pendientes"
---

# Lote de pruebas y revisiones internas pendientes de 2.4

Nada cambia para quien usa Yala: solo se tocan pruebas, un banco de scripts y la tabla de tiempos del CI.

- **Guía de avisos de apps (YAL-462).** La prueba espera el detalle con Yape configurada, no «Empezar».
- **Bandeja desde la notificación.** El borrador fingido llega a los 16 s: hay tiempo de ver «Buscando…» aunque el primer
  arranque sea lento.
- **«Pagar ahora».** La prueba contesta la alerta de posible duplicado si sale.
- **`EmpujonFinDeArranqueTests`.** Sin esperas fijas.
- **`verificado-en-commit-test.sh`.** Un commit que no se hace es un rojo. Antes se saltaba la comprobación y el banco salía
  verde. Eran once casos.
- **`qa/ci-unit-tiempos.json`.** Regenerado con las corridas 52208768852, 52050194831 y 52051873104, las tres con el PR
  #1716 dentro: 2.649 suites (antes 2.614) y 2.448 s sumados (antes 3.110).
- **`bash-variable-pegada.sh` ya miraba los scripts sin añadir** desde el commit `761dbe9ef8`: no se tocó. Ningún otro paso
  de `gate-ci-checks.sh` tiene ese hueco.
