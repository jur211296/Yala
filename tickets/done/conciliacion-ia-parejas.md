---
id: conciliacion-ia-parejas
status: done
priority: high
area: "conciliador, gateway de IA"
created: 2026-12-22
updated: 2026-12-23
card: YAL-712
source: "encargo 2026-12-22-conciliacion-ia-parejas"
---

# ¿Son el mismo gasto?: preguntar antes de duplicar al conciliar

Una compra registrada el viernes que el banco asienta el lunes, o que el banco escribe con otro nombre o con la propina
sumada, salía como nueva y se duplicaba.

## Qué cambia para quien usa la app

- Lo obvio se empareja solo: mismo monto, nombre parecido y un fin de semana en medio.
- Lo que solo se parece sale antes de lo que falta, en «¿Son el mismo gasto?», una tarjeta a la vez (opción B de Jürgen):
  «Sí, es el mismo» lo enlaza, toma el monto del banco si es otro y aprende su nombre; «No, agregar aparte» lo deja como
  nuevo. Se puede deshacer, y lo que no se contesta no se registra. Ningún cobro sale como
  nuevo mientras quede libre un registro del mismo monto sin descartar: un «No» puede traer otra pregunta.
- La IA revisa lo que quedó sin pareja. Si falla o tarda más de 12 s, la conciliación sigue con las reglas del teléfono.
- Con los datos en iCloud, la primera vez pide permiso: ahí viajan registros y el permiso de siempre no lo decía.
- Lo pagado a fin de mes y asentado en el siguiente también se pregunta, y no se cuenta dos veces.

## Contrato con el gateway

Tarea nueva `statement.match` en `X-Yala-Task`, cubo `inbox`, 64 KB, JSON estricto `{pairs: [{bank_id, yala_id, confidence,
reason}]}`. Con un gateway sin desplegar, la app recibe un error y sigue sin la IA.

## Decisiones

En `docs/propuestas/2026-12-22-conciliacion-ia-parejas/decision.md`; las técnicas, en el Paso 0 del encargo y en
`.claude/rules/ai-gateway.md`.

## Medido

`gpt-6-luna` en `low`: 97,9 % en 32 casos inventados, sin pares inventados (`gateway/bench/results/2026-12-23/`). Sin medir
con estados de cuenta reales.

## Residuales aceptados

- Con varios cobros y registros idénticos en pocos días y varios «No» cruzados, un «Sí» puede volver a preguntarse. No
  duplica dinero (revisor, 23-dic-2026).
- Si el mes anterior se cerró con «Ajustar» por un cobro aún sin asentar, el «Sí» de este mes no deshace ese ajuste.

## Pendiente

- Desplegar `gateway/` a producción (Dan). Hasta entonces solo preguntan las reglas del teléfono.
