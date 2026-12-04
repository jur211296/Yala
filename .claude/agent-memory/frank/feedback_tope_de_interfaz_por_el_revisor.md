---
name: tope-de-interfaz-por-el-revisor
description: Si el revisor con checklist pide pruebas de interfaz que pasan del tope de 30 min del encargo, Jürgen las quiere corridas (2-dic-2026)
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: "El revisor pide más interfaz que el tope"
---

Cuando el gate ya llena el tope de 30 min de interfaz del encargo y el revisor con checklist pide clases extra (lote L07:
AccountCardPickers, SplitCalculator y EdgeCases, ~8 min), Jürgen eligió correrlas aunque se pase del tope, y anotarlo en
«Decidido sin consultar» del cierre.

**Why:** lo que pide el revisor es la prueba de un ítem de la checklist; dejarlo «no corrido» deja el ítem en PIDE y sin
veredicto. Pasarse unos minutos le cuesta menos que un PR sin esa red.

**How to apply:** en semi, pregunta igual con `preguntar-bot` (el tope es del encargo, no tuyo), con la opción de
correrlas como recomendada, y mientras llega la respuesta deja corriendo la tanda del gate. Relacionado:
[[gate-tras-el-tope-de-pruebas-ui]].
