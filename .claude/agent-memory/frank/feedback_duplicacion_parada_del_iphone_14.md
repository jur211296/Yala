---
name: duplicacion-parada-del-iphone-14
description: Si Device MCP tiene el iPhone 14 en «mirroring stopped», Jürgen autorizó (5-dic-2026) reactivarlo con start_mirroring para medir en Yala Dev; el 18 Pro Max sigue prohibido
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "Duplicación parada del iPhone 14: se reactiva"
---

Con el iPhone 14 («iPhone de JURGEN», iPhone14,7) en «mirroring stopped», `select_device` falla y la herramienta pide
permiso para `start_mirroring`. El 5-dic-2026 (tirones 2.3.1 · 6) Jürgen eligió que la sesión lo reactive ella misma: es
el iPhone de QA y el encargo ya da permiso para usarlo por Device MCP. Solo Yala Dev con la semilla de prueba; ni
TestFlight ni el «iPhone de Jurgen» (18 Pro Max, personal, prohibido para QA).

**Why:** la duplicación la suele dejar parada otra sesión al cerrar; preguntar cada vez frena la medición.

**How to apply:** comprueba que nadie tiene el candado (`~/Claude/flota/candados/`) y que no hay otra sesión de Yala
midiendo; entonces `start_mirroring` del 14 sin preguntar. Si falla, sigue con el simulador y anótalo en el cierre.
Ver [[iphone-14-libre-para-pruebas]], [[el-iphone-de-pruebas-es-el-14-por-cable]].
