---
id: 2026-12-31-flujo-de-dinero-web-suma-sin-signo
status: backlog
priority: low
area: "web, reports"
created: 2026-12-31
updated: 2026-12-31
source: Revisión de YAL-922 (sesión 5 de la cadena de devoluciones).
---
# Tres datos de la web tratan una devolución distinto que el iPhone

Ninguno cambia hoy una cifra que la persona vea. Los dos primeros son anteriores a YAL-922.

1. **El flujo de dinero.** `webapp/src/worker/lecturas/sankey.ts` suma valores absolutos (`calcularFlujo` y la carga de
   `entradas`). Con Comida en +20 a favor y Taxi en 50, la respuesta dice 70 y trae Comida; el iPhone dice 50 y no la dibuja
   (`SankeyFlowCalculator`, YAL-830). La pantalla no lo enseña: dibuja con la lectura de Estadísticas y de ésta solo toma los
   pagos planificados y el aviso.
2. **Gastos raros para Yala IA.** `resumenParaIA.ts` deja fuera de la media los gastos que quedaron en cero o a favor; el
   iPhone (`AnomalyDetectionCalculator`) los promedia. Con 100 y otro 100 devuelto entero, un gasto de 120 sale raro solo en el
   iPhone.
3. **El «≈» de «Gastado» en la ficha de una cuenta.** Si una devolución se convirtió con una tasa dudosa, la web marca la
   categoría y no el total; el iPhone marca los dos. La duda ya llega a `flujoDeApuntes` (`cuentas.ts`); falta el campo en
   `FlujoDeCuenta` y pintarlo.

**Listo cuando** las tres lecturas den lo mismo que el iPhone con un gasto devuelto de más y con una devolución de tasa dudosa, con su prueba.
