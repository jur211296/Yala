---
name: feedback-gasto-de-uso-lo-aprueba-jurgen
description: Una corrida que gasta uso del plan o dinero (eval de /code-review, revisiones en lote) no se lanza con un «Correr» del menú; Jürgen la paró el 16-dic-2026 y preguntó por los créditos API de Startup
metadata:
  type: feedback
  indice: raiz
---

Una corrida que consume uso del plan de Claude o dinero (p. ej. `claude code-review eval run`, 15 revisiones,
$3.75–$22.50 a precio de API) no se lanza aunque el menú de AskUserQuestion vuelva con «Correr»: esa respuesta pudo
darla el bot o el vigía de menús, no Jürgen. El 16-dic-2026 la paró a los segundos: «No corras nada, no gastaremos
dinero», y preguntó si se podían usar los créditos API gratuitos de la cuenta Startup.

**Why:** Jürgen dimensiona el gasto él mismo ([[feedback-gasto-a-la-medida-del-trafico]]); un encargo que dice
«acepta el límite de costo» no basta cuando el gasto sale del plan y no de créditos.

**How to apply:** antes de cualquier corrida con costo, deja todo listo (set guardado, comando y costo) y pregúntale
a Jürgen directo en el chat de dónde sale el gasto (plan, créditos de uso o créditos API de Startup). Sin su sí
explícito en texto, no se corre.
