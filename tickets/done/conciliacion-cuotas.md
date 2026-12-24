---
id: conciliacion-cuotas
status: done
priority: high
area: "conciliador, gateway de IA, cuotas"
created: 2026-12-22
updated: 2026-12-23
card: YAL-715
source: "encargo 2026-12-23-conciliacion-cuotas"
---

# Conciliación de cuotas: leer la tabla, considerar el interés y proponer la compra completa

El estado de cuenta de una tarjeta suele traer las compras en cuotas en una tabla aparte, con interés. Yala no la leía, el
interés descuadraba la cuota y una compra que faltaba se proponía como un gasto suelto cada mes.

## Qué cambia para quien usa la app

- La tabla de cuotas se lee con sus campos, aparte de los gastos. Si el banco repite la cuota entre los movimientos, entra
  una vez.
- Una cuota con interés de una compra que ya está en cuotas sale como «ya registrada» y el saldo cuadra.
- Una compra que falta se propone completa (total, cuotas, fecha original e interés), en su tarjeta, con «Solo esta cuota»
  como alternativa. Si el banco no dice el total, se calcula, se marca con «≈» y se puede corregir.
- Si la compra ya está como un solo gasto, Yala ofrece pasar ese gasto a cuotas en vez de crear otro.
- Avisa cuando la compra completa contaría algo dos veces, y entonces viene «Solo esta cuota»: cuotas anteriores registradas
  como gastos sueltos, una compra de antes del saldo inicial o del último ajuste, o un registro parecido (otra compra en cuotas
  o un gasto de grupo).
- El panel de abajo del resultado es sólido, en toda la conciliación: transparente se veía «sobrepuesto» (Jürgen).

## Contrato con el gateway

`statement.read` devuelve además `installments` (opcional y nullable). Sin él, la página se lee como antes. `photo.read` no
cambia.

## Decisiones

En `docs/propuestas/2026-12-23-conciliacion-cuotas/decision.md`; las reglas durables, en `.claude/rules/ai-gateway.md`.

## Medido

`gpt-6-luna` en `low`, un estado de cuenta inventado con tabla de 4 filas y 8 movimientos: 3 de 3 lecturas exactas
(`gateway/bench/cases/conciliacion-cuotas/`), por texto. Sin medir con una página escaneada ni con estados de cuenta reales.

## Residuales aceptados

- «A la Bandeja» lleva la compra con su total y su fecha, sin las cuotas: el borrador no tiene dónde guardarlas.
- «Dejarla como está» se vuelve a ofrecer en la conciliación siguiente.
- Si la persona ya apuntó a mano el interés del mes, la compra completa lo apunta otra vez. Ya pasaba con cualquier compra con
  interés.
- Un solo «INTERESES» para varias compras, con una ya en cuotas: ticket
  `conciliacion-interes-junto-con-una-cuota-ya-registrada`.

## Pendiente

- Desplegar `gateway/` a producción (Dan). Hasta entonces la app pide la tabla igual, porque las reglas van en su mensaje; el
  esquema solo la fija.
