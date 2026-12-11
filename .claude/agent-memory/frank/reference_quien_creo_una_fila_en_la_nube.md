---
name: reference-quien-creo-una-fila-en-la-nube
description: Para saber qué dispositivo y cuándo creó un borrador o registro de la cuenta real de Jürgen en Modo Nube — SQL de solo lectura en Supabase producción; el sufijo del HLC es el nodo del dispositivo
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Quién creó una fila en la nube"
---

Medido el 2026-12-11 (card YAL-380, pendientes fantasma en la Bandeja). Dos vías, las dos solo lectura:

1. **Conector de Yala** (`ver_bandeja`, `listar_recurrentes`, `buscar_movimientos`, zona `America/Lima`): lo que la
   persona ve. Sin ids ni dispositivo.
2. **Supabase MCP, proyecto `yala-modo-nube-production`** (`kefvaiymtgytemwbltlz`), `execute_sql` con SELECT:
   tablas `inbox_drafts` (columna `source_scheduled_payment_ref`) y `tx_items` (`scheduled_payment_ref`; no
   `transaction_items`). `created_at` es el `createdAt` del aparato, no la hora del servidor; `server_seq` da el orden.
   **El sufijo de `hlc` (`…-0001-<nodo>`) identifica el dispositivo**: así se vio que los fantasmas venían de otro
   teléfono de la cuenta, todos con el mismo milisegundo.

**Why:** dio la causa en minutos sin tocar el iPhone ni pedirle nada a Jürgen; razonar sobre el código daba tres
hipótesis.

**How to apply:** ante un «apareció de la nada» con datos reales en Modo Nube, consulta antes de reproducir. Nunca
escribas ahí: es la cuenta real.
