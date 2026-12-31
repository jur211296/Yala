---
id: 2026-12-31-saldo-en-dolares-de-la-hoja-y-de-la-tarjeta-con-otra-tasa
status: backlog
priority: low
area: "app"
created: 2026-12-31
updated: 2026-12-31
source: Encontrado por el revisor con checklist en YAL-891.
toca:
  - Yala/App/Logic/Paridad4EstadisticasReportes/DesgloseDelSaldo.swift
  - Yala/Utils/AccountBalanceCalculator.swift
---
# Una cuenta en dólares con movimientos en soles puede enseñar dos saldos en dólares

**Qué pasa.** Si a una cuenta le quedan movimientos en otra divisa (cambió su divisa en otro teléfono y el historial convertido aún no llegó), su cifra en dólares no sale igual en dos sitios. La hoja del «?» del Panel la convierte al cambio de hoy; la tarjeta de la cuenta, al cambio de la fecha de cada movimiento.

**Leído en el código el 31-dic-2026, sin reproducir en pantalla.** Con todos los movimientos en la divisa de la cuenta, que es lo normal, las dos cifras coinciden. La hoja usa el cambio de hoy a propósito: así sus filas suman el saldo grande.

## Cómo se sabe que está listo

Con una cuenta en dólares que tiene un movimiento en soles de otro mes, la hoja y la tarjeta enseñan los mismos dólares, y las filas en la divisa principal siguen sumando el saldo grande.

## Plan

Dueño: Frank. Revisar antes del 14-ene-2027. La cifra en la divisa de la cuenta de la hoja se toma de la misma función que la tarjeta; la de la divisa principal no cambia.
