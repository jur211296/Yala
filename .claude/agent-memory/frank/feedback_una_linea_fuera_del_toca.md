---
name: una-linea-fuera-del-toca
description: Un arreglo que pide una línea fuera del `toca:` se consulta con opciones y se aprueba si nadie más la tiene en su toca (29-nov-2026)
metadata:
  type: feedback
  indice: raiz
  titulo: "Una línea fuera del toca"
---

El 29-nov-2026 el punto 3 del encargo «Repintado SE, Estadísticas y moneda» pedía cambiar una línea de
`DetailContainerView.swift`, fuera del `toca:`. Pregunté con dos opciones (A: tocar solo esa línea, con el resto en los
ficheros del encargo; B: ticket) y llegó «OK opción A: toca solo esa línea (no hay sesión viva, encargo pendiente ni PR
abierto que la tenga en su toca), anótalo en «Decidido sin consultar»».

**Why:** el `toca:` existe para que dos sesiones no choquen; si nadie tiene ese fichero, una línea acotada no choca.

**How to apply:** ante un arreglo que necesita salir del `toca:`, deja todo lo posible dentro, mide antes con
`turno_merge.py ver` si otra sesión o PR tiene el fichero, y pregunta con la opción mínima recomendada; mientras
llega, avanza con lo demás. La aprobación va a «Decidido sin consultar» del cierre. Ver [[la-condicion-del-encargo-puede-no-ser-suya]].
