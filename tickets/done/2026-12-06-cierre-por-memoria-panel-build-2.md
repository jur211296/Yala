---
id: 2026-12-06-cierre-por-memoria-panel-build-2
status: done
priority: high
area: stability
created: 2026-12-06
updated: 2026-12-06
card: tablero-yala-se-cierra-por-exceso-de-memoria-wat-iq0m
source: "Sentry YALA-IOS-B y YALA-IOS-1G, TestFlight 2.3.1 (2), iPhone 14 de QA, 6-dic 02:29 Lima"
---

# Cierre por memoria en el Panel con 2.3.1 (2): lo cerró la verificación

A las 02:29 del 6-dic Sentry registró un WatchdogTermination de Yala en el Panel, siete minutos después de su primer aviso
de memoria baja, durante la verificación de los tirones con Instruments en «todos los procesos».

## Conclusión: no es de Yala, no se cambia código

- Los siete WatchdogTermination de 2.3.1 coinciden con los cierres a la fuerza que hizo la verificación para empezar cada
  pasada en frío: 02:00:51 y 02:30:50 en la build 2 (Sentry: 02:00 y 02:29:54), y de 20:23 a 21:38 en la build 1 (Sentry:
  5 eventos en esa franja).
- El iPhone 14 no tiene ningún informe de iOS por memoria (JetsamEvent) el 6-dic. El del 5-dic a las 20:52 solo mató a un
  agente del sistema; Yala seguía viva en primer plano con 135 MB.
- El aviso de memoria baja fue real y lo provocó la medición: llegó al arrancar la traza de Activity Monitor tras guardar
  trece trazas de ~470 MB; al teléfono le quedaban 64 MB, y Yala usaba ~170 MB de los ~3 GB que iOS le deja.
- El hilo principal no estaba bloqueado: Yala gastó 1,2–1,3 % de CPU en cada minuto del reposo de 02:21 a 02:29.

La evidencia entera, en `docs/qa/estabilidad-2-3-1/cierre-por-memoria-panel.md`. El ruido que deja el QA en Sentry va en
`2026-12-06-sentry-cuenta-cierres-forzados-del-qa-en-testflight`.
