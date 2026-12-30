---
id: rendimiento-iphone14-animaciones
status: done
priority: high
area: "performance, animations"
created: 2026-12-29
updated: 2026-12-29
source: Encargo de Jürgen (YAL-845).
---
# Fluidez en el iPhone 14: qué traba, qué parpadea y qué no

**Informe visual:** https://claude.ai/artifact/DQNwDkRikEbGq1rKkpzyrR (copia en `docs/rendimiento/2026-12-29-iphone14/index.html`).

**Conclusión.** Las animaciones nuevas no son la causa de las pausas: con y sin ellas dan parecido. Lo que congela es el cálculo en el hilo principal al entrar, al cambiar de período y al guardar.

| | Peor congelamiento | Ticket |
|---|---|---|
| Entrar a Presupuestos | 849 ms (2.3.1: 327-356) | `2026-12-29-rendimiento-lote-1` |
| Distribución, volver a «Este mes» | 792 ms | `2026-12-29-rendimiento-lote-2` |
| Después de guardar un gasto | 687 ms | `2026-12-29-rendimiento-lote-3` |
| Entrar a Flujo de caja / Comparativa | 473 / 353 ms | `2026-12-29-rendimiento-lote-4` |
| Volver al Panel / abrir un grupo | 319 / 393 ms | `2026-12-29-rendimiento-lote-5` |
| La Gota con la app quieta | 13,5 % de procesador | `2026-12-29-rendimiento-lote-6` (espera decisión) |

**Parpadeos vistos en vídeo.** El título de Estadísticas en la primera entrada (lote 2), el esqueleto encima de los gastos al abrir un grupo (lote 5) y Presupuestos vacía 0,7 s (lote 1).

**Arreglado aquí.** La Gota del «+» respiraba a 30 dibujos por segundo; ahora a 8, y a 30 en el parpadeo y los gestos (comprobado en vídeo en el simulador: 8 cuadros por segundo respirando, 30 en el salto). Procesador en reposo: de 28,4 a 13,5 % (Yala más `backboardd`, tres repeticiones por lado).

**Límites.** Todo por Wi-Fi y sin cargar, batería de 49 a 2 %: varias acciones tienen una sola repetición, anotada junto a su cifra. Sin medir porque se acabó la batería: el arranque en frío, una pasada con 16.000 movimientos y desplazar el Panel con la Gota nueva. Bandeja (2 borradores) y Pagos (ninguno este mes) no estaban cargadas.

**Descartado.** El vidrio de los botones de Comparativa: con y sin él se desplaza igual.
