Yala
# Medir si el flotante que aparece al bajar frena el scroll y comparar contra botones bajo el hero con flotante siempre visible (solo informe)
---
toca: docs/analisis/flotante-vs-botones-hero, tickets/backlog/2026-12-02-analisis-flotante-vs-botones-hero.md
esfuerzo: high
cierre: propuesta-visual
---

## Contexto
Jürgen nota demora al hacer scroll en distintas páginas de Yala y sospecha del botón flotante «+» que aparece al bajar. Hoy, en varias pestañas, hay botones de acción justo debajo del hero y el flotante solo asoma al bajar. Antes el flotante estaba siempre visible. Jürgen quiere decidir de una vez entre dos diseños:
- A) Estado actual: botones bajo el hero y flotante que aparece al bajar.
- B) Quitar los botones bajo el hero y dejar el flotante siempre visible, como antes.
Es trabajo de 2.4 y es SOLO INFORMATIVO: no se cambia nada de la app que se publica. Parte de lo que ya se midió: `tickets/done/2026-11-26-analisis-rendimiento-calentamiento-scroll-iphone14.md`, `2026-11-26-eficiencia-5-render-del-scroll.md`, `2026-11-23-estadisticas-fluidez-scroll-y-chips.md`, `2026-11-20-registros-fluidez.md`, y los PR de los flotantes (fab-registros-y-restos-chicos, ui-fab-nuevo-presupuestos-grupos, consistencia-boton-nuevo-vs-fab). Léelos primero para no repetir mediciones ni método.

## Qué se pide
1. Mapa de lo que hay hoy: en qué pantallas hay botones bajo el hero y/o flotante, cómo aparece y desaparece el flotante (qué estado del scroll lo dispara y si provoca re-render de la vista), y qué pantallas quedarían distintas en B.
2. Medición en el iPhone 14 real por Device MCP (no en simulador, que no sirve para fluidez) de A contra B, con la misma data de prueba pesada que usaron los análisis anteriores. Para B arma una variante temporal en tu worktree (botones bajo el hero fuera y flotante fijo); esa variante es solo para medir: no se commitea, no se sube ni se mezcla, y al terminar el worktree queda limpio. Escenarios, mínimo estos:
   - bajar rápido de arriba abajo en cada página principal;
   - cambiar de pestaña o página y bajar rápido de inmediato;
   - entrar a una pantalla, salir y volver a entrar bajando;
   - subir y bajar repetido pasando por el punto donde aparece o se va el flotante.
   Mide lo comparable entre A y B (fotogramas perdidos o hitches, tiempo de hilo principal, picos, el mismo método de los análisis previos) y repite cada escenario las veces necesarias para que la diferencia no sea ruido. Si la diferencia es menor que la variación entre repeticiones, dilo así.
3. Responde la pregunta de fondo con evidencia: ¿la demora al scrollear es por el flotante que aparece al bajar o viene de otra cosa? Si viene de otra cosa, nómbrala con el dato que la señala y di cuánto pesaría.
4. Análisis de experiencia de uso, no solo de eficiencia: qué contenido tapa el flotante siempre visible (panel, registros, listas, última fila, teclado, iPad o iPhone girado), qué tan cerca queda del pulgar y qué tan intuitivo es añadir un registro desde ahí, contra los botones bajo el hero (visibles al entrar, pero lejos del pulgar y fuera de vista al bajar). Con capturas reales del iPhone 14 de A y B en las pantallas donde más cambia.
5. Una recomendación clara, A, B u otra variante si los datos la apuntan, con la razón en una frase y lo que costaría implementarla. Si recomiendas cambiar, deja el alcance para una card de 2.4 sin crearla en implementación.

## Qué NO hay que tocar
- Nada de código de la app, de pruebas ni de recursos queda cambiado en el PR. Solo se escribe en `docs/analisis/flotante-vs-botones-hero/` y en el ticket indicado en `toca:`.
- No se cambia la configuración de CloudKit ni `.ckdb`.
- No se sube a TestFlight ni se publica nada.
- Sin firma de IA en commits ni PR.

## Cómo se sabe que está bien
- Un artifact visual de Claude (no Markdown ni PDF) con: el veredicto arriba (¿es el flotante el culpable? ¿A o B?), una tabla compacta A contra B por escenario con los números, las capturas antes y después, y el análisis de experiencia. Fácil de leer en el celular, poca letra por celda.
- Los datos crudos y el método quedan en `docs/analisis/flotante-vs-botones-hero/` para repetirlos.
- La variante temporal de B no queda en ningún commit.
- El cierre enlaza el artifact y dice con claridad qué decisión le toca a Jürgen.

## Cierre
Cierre propuesta-visual: deja el artifact, queda esperando la decisión de Jürgen y no mergea la variante. Este encargo corre pruebas en el iPhone 14: usa el candado del dispositivo; si está ocupado, haz primero lo que no lo necesita y vuelve, sin reintentos ciegos.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Con qué build se mide?** → Copia `Release-Dev` optimizada con `DEBUG` solo en la copia, el mismo montaje del lote de rendimiento del 26-nov.
Por qué: Debug exagera SwiftUI y falsea la comparación; así los números se comparan con los del 26-nov. Alternativa descartada: TestFlight de producción (no deja sembrar 16 k ni se puede parchear B).

**D2 · ¿Cómo se construye B sin tocar el repo?** → Script `variante_b.py` que parchea una COPIA fuera del worktree (sin fila/píldora y flotante en `true` desde el inicio); el script sí va al PR como método, el parche no.
Por qué: el encargo exige que la variante no llegue a ningún commit y que sea repetible. Alternativa descartada: rama temporal (deja rastro y riesgo de mezclarla).

**D3 · ¿Qué se compara?** → Por ventana de escenario: % de hilo principal, tirones/s y peor tirón (Hitches), pasadas fuera de pantalla, térmico, y el peso de las pilas del flotante. Media ± desviación por variante; solo cuenta lo que supera la variación entre pasadas.
Por qué: es lo que pide el encargo y lo que permite decir «ruido» con dato. Alternativa descartada: FPS medio (esconde los tirones).

**D4 · ¿Cuántas repeticiones?** → Tres pasadas por variante en orden balanceado A1 B1 B2 A2 A3 B3.
Por qué: el calor y la hora pesan; balancear evita que caigan del mismo lado. Alternativa descartada: AAA y luego BBB.

**D5 · ¿Dónde viven los datos?** → `docs/analisis/flotante-vs-botones-hero/` (README, scripts, json/txt/csv por pasada); las `.trace` (~60 MB) quedan fuera del repo, en la carpeta de entregas.
Por qué: el `toca:` del encargo; las trazas no caben razonablemente en git.

**D6 · ¿Se crea la card de 2.4?** → No. El informe deja el alcance y el costo para que Jürgen decida; el ticket indicado en `toca:` se crea en `tickets/backlog/` como registro del análisis.
Por qué: el encargo dice «sin crearla» y el cierre es propuesta-visual.

**D7 · Decisiones pendientes de Bandeja (ADR-082)** → No se incorporan aquí: son de Bandeja y este encargo es un análisis sin código. Se dice en el cierre y no se borran.
