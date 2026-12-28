---
name: semilla-realista-no-tiene-tarjeta
description: "El perfil `realista` no trae tarjeta de crédito: «Tu saldo hoy» y «Tu dinero hoy» coinciden y la comparación no prueba nada; usa `tarjeta-dos-lineas` (1,390.50 frente a 2,933.30)"
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "`realista` no tiene tarjeta: saldo = dinero"
---

Medido el 2026-12-27 (YAL-24): con `-uitest-seed realista` el Panel no pinta la línea chica «Tu dinero hoy», y parece una
regresión. No lo es: sin tarjeta las dos cifras son el mismo importe. Para capturas o pruebas del hero,
`-uitest-seed tarjeta-dos-lineas` con `-defaultPeriod thisMonth`.

**Why:** hice cuatro capturas de «después» en las que la app vieja y la nueva habrían enseñado lo mismo.

**How to apply:** antes de capturar una cifra que puede ser una de dos, comprueba que en esos datos son distintas. La
cifra elegida se fuerza con `-cifraGrande.elegida saldo|dinero|queda`, y «Solo gastos» con `-uitest-expenses-only`.
