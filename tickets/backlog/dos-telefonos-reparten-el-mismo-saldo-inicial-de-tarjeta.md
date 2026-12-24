---
id: dos-telefonos-reparten-el-mismo-saldo-inicial-de-tarjeta
status: backlog
priority: medium
area: "credit-cards, sync"
created: 2026-12-23
updated: 2026-12-23
source: "encargo 2026-12-23-dinero-2-grupos-ventas-tarjetas-panel (YAL-730)"
---

# Dos teléfonos sin conexión pasan a cuotas partes del mismo saldo inicial y la deuda crece

Medido en `DosTelefonosSaldoInicialMedicionTests`: con 4.000, si uno pasa 1.000 a cuotas y otro 500, al sincronizar quedan
5.000 o 4.500, según qué saldo se guardó el último. Cada teléfono guarda «lo que queda» como un importe cerrado.

## Propuesta

Que el saldo inicial guarde siempre todo lo que debías y que lo que queda al contado se calcule restando las partes.
Pide convertir los saldos ya repartidos y mantener compatibles la versión anterior y la web. Espera decisión de Jürgen.
