---
id: 2026-12-30-cash-flow-help-explains-the-net-not-the-closing-balance
status: backlog
priority: low
area: "reports"
created: 2026-12-30
updated: 2026-12-30
source: Encargo paridad2-flujo-consulta (YAL-862).
toca:
  - Yala/App/Logic/HeroClaroLogic.swift
---
# Flujo de caja: el «?» de un mes que no es el actual explica otra cifra

**Qué ve la persona.** En el iPhone, en un mes pasado o que viene, la cifra grande dice «Terminarías con S/ 13,006» y su «?» explica «lo que entra menos lo que sale en ese mes», que es otra cantidad.

**Causa, leída en el código (no probada en un teléfono).** `HeroClaroLogic.cashFlowTopic` solo da la explicación del cierre en el mes en curso; `CashFlowMonthDetailView.monthSummary` enseña el cierre en todos los meses con saldo.

**Arreglo.** Una explicación propia para el cierre de otro mes. Yala web ya la tiene en los 16 idiomas (`ayudaMes` en `webapp/src/client/i18n/areas/flujo-linea.ts`).

## Cómo se sabe que está listo

Con un mes que viene elegido, el «?» habla del saldo con el que termina ese mes, en los 16 idiomas.
