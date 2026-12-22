---
name: antes-de-sumar-mira-si-ya-esta
description: Un ticket que dice «esta pantalla no suma X y la otra sí» puede tener el fallo en la que suma; mide si el saldo ya lo cuenta antes de igualarlas
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: "Antes de sumar, mira si ya está sumado"
---

Cuando dos pantallas difieren y el ticket pide que la segunda sume lo que suma la primera, mide primero cuál está bien.

**Why:** en YAL-126 (21-dic-2026) el ticket pedía sumar la devolución del préstamo al «Al 30». Con los ajustes de fábrica lo
prestado ya estaba en el saldo (cuenta de Grupos), y el que contaba doble era el Flujo: obedecer habría igualado las dos
pantallas en una cifra inflada.

**How to apply:** escribe el caso con números («tengo 1,000, presto 500, me los devuelven: ¿1,000 o 1,500?») con cada
interruptor en sus dos posiciones antes de tocar código. Y pásale el cambio al revisor pidiéndole dinero, no solo los ítems:
ahí salieron tres casos más que mis pruebas no cubrían.
