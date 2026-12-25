---
name: los-rojos-se-listan-enteros
description: Tras una corrida en rojo, sacar del log la lista completa de pruebas caídas antes de arreglar; un `| head` se comió tres y lo cazó el revisor
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: Los rojos se listan enteros
---

Tras una corrida en rojo, saca la lista de pruebas caídas del log completo, una línea por prueba y sin `head`, y cuéntala
contra el «failed with N issues». Arregla esa lista, no lo primero que se vio.

**Why:** el 25-dic-2026 (lote chico, YAL-703) un `grep "✘" | head -20` del resumen enseñó 3 pruebas caídas; había 3 más, de
cableado, y las siguientes corridas solo repetían las vistas. Las encontró el revisor con checklist leyendo el log.

**How to apply:** `grep -E "✘ Test .*failed after" <log> | sort -u | wc -l` antes de tocar nada. Al recortar la salida para no
llenar el contexto, recorta columnas (`cut -c`), no filas.
