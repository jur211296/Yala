---
name: conector-yala-lee-la-cuenta-real
description: El conector de Yala de claude.ai (listar_cuentas, buscar_movimientos) lee la cuenta real de Jürgen en solo lectura; sirve para diagnosticar sin tocar el iPhone 14, pero no trae los campos de cuotas
metadata:
  type: reference
  indice: entorno
  titulo: Conector de Yala para leer la cuenta real
---

Las herramientas `mcp__claude_ai_Yala__*` leen los datos de Jürgen en la nube de Yala: cuentas con saldo de hoy y
movimientos con nota, categoría, cuenta y si son de grupo. Todas leen salvo `apuntar_movimiento`, que deja un borrador en
su Bandeja: no se usa para diagnosticar.

**Why:** el 11-dic-2026 (card YAL-391) bastó con `buscar_movimientos` de su tarjeta para ver que las compras grandes
estaban registradas enteras, sin cuotas; no hizo falta conducir el iPhone 14 con su cuenta real.

**How to apply:** úsalo antes que el teléfono cuando el encargo permite «mirar su cuenta solo para leer». No trae
`installmentCount` ni la primera cuota: lo de cuotas se infiere por montos y notas. Sus cifras no van a nada publicado
(artifact público, PR): se cuentan en cualitativo.
