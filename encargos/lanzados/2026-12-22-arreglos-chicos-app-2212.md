Yala
# Arreglar cinco detalles de la app: montos ocultos en Compartido, aproximados en el aviso de presupuesto, nombres con texto grande en la boleta, préstamo con fecha futura y una prueba de Compartido

---
cierre: cierra-sola
esfuerzo: high
release: no
card: YAL-698
escrito: 2026-12-22
pruebas-ui: si
toca: Yala/App/Views/Compartido/CompartidoChips.swift, Yala/App/Views/Compartido/CompartidoPersonCard.swift, Yala/App/Views/Groups/GroupsContainerView.swift, Yala/Services/BudgetAlertService.swift, Yala/App/Views/DividirBoleta/DividirBoletaLineaSheet.swift, Yala/App/Logic/Calculators/ProjectedFlowBuilder.swift, Yala/App/Logic/FlujoMotorMes/FlujoMotorMesEntrada.swift, YalaUITests/CompartidoSeccionPersonas/CompartidoSeccionPersonasUITests.swift, YalaTests/ArreglosChicosApp/, tickets/backlog/future-dated-loan-or-payment-is-not-projected-in-its-own-month.md, tickets/done/arreglos-chicos-app-2212.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día («Encola los arreglos chicos»).

## Contexto

Cinco detalles que dejaron anotados cierres recientes de Yala. Ninguno está resuelto en `origin/2.4` al escribir esto. Algunos tienen ticket en el repo; dos tickets todavía están solo en el PR #1650 («Boleta al céntimo, tarjeta con tu deuda en positivo y aviso propio para los préstamos»), que sigue abierto: léelos con `git fetch origin pull/1650/head` y `git show FETCH_HEAD:<ruta>`. No esperes ese PR.

1. **Compartido muestra montos aunque los ocultes con el ojo.** Con el ojo del Panel en «ocultar», la frase de Compartido calla las cifras, pero el total y las tarjetas de esa pantalla las siguen mostrando. Ya pasaba antes. La pantalla de Compartido vive en `Yala/App/Views/Groups/GroupsContainerView.swift` y sus piezas en `Yala/App/Views/Compartido/`. El PR #1654 también cambió esa frase: respeta lo que hizo.
2. **El aviso de presupuesto no marca los montos aproximados.** La notificación de presupuesto escribe los montos sin la marca ≈ aunque el tipo de cambio sea aproximado. En `origin/2.4`, `BudgetAlertService` calcula la magnitud aproximada pero solo la pasaba a la tarjeta en vivo; el PR #1658 («Presupuesto sin tarjeta en vivo») quita esa tarjeta y esos datos. Usa la misma regla de ≈ que el resto de la app.
3. **Los nombres no se leen al dividir una boleta con texto muy grande.** En la hoja de la línea de «Dividir una boleta», modos Porciones y %, con tamaño de accesibilidad, los botones − ×N + se quedan con el ancho y el nombre sale en una columna de una letra. Ticket: `tickets/backlog/receipt-line-portions-row-crushes-names-at-large-text.md` (en el PR #1650). La regla de diseño pide que a tamaños de accesibilidad la fila baje el control a su propia línea (`AdaptiveRowStack`).
4. **Un préstamo con fecha futura no mueve el saldo de ese mes.** Con los grupos fuera del saldo, un préstamo o un abono con fecha futura no mueve el saldo del mes en que cae. Ticket en `origin/2.4`: `tickets/backlog/future-dated-loan-or-payment-is-not-projected-in-its-own-month.md`, con el arreglo propuesto.
5. **Una prueba de Compartido falla siempre.** `CompartidoSeccionPersonasUITests#test_people_cardNamesWhereYouShare` cae siempre porque la tarjeta de Ana queda fuera de la pantalla. Ticket: `tickets/backlog/compartido-people-uitest-needs-scroll-to-reach-ana.md` (en el PR #1650). No es un fallo para quien usa la app.

## Qué se pide

1. Compartido respeta el ojo: con montos ocultos, el total y las tarjetas tampoco muestran cifras, igual que el resto de la app.
2. El aviso de presupuesto marca con ≈ los montos aproximados, con la misma regla que las pantallas.
3. Con texto muy grande, el nombre y el importe de cada persona se leen completos en Porciones y en %, también en los campos de % y Monto de esa fila.
4. Un préstamo o un abono con fecha futura mueve el saldo proyectado del mes en que cae, sin contar nada doble, en los dos motores.
5. La prueba de Compartido › Personas se desplaza hasta la tarjeta de Ana antes de leerla y sigue comprobando que sale una sola vez.
6. Cada arreglo con su prueba cuando se pueda, y capturas antes y después de lo que se ve (puntos 1, 2 y 3). Mueve a `tickets/done/` los tickets que cierres.

## Qué NO hay que tocar

- El cálculo de saldos y proyecciones con fechas normales, y lo que ya entró del flujo de caja con préstamos.
- El resto de avisos y notificaciones.
- `gateway/`, `webapp/` y `Web/`.

## Cómo se sabe que está bien

Los cinco puntos resueltos o explicados con evidencia si alguno ya no pasa. La prueba de Compartido › Personas pasa varias veces seguidas. Pruebas en verde y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente en el código; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN») por Device MCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún PR ajeno (#1650, #1654, #1658). Si alguno toca los mismos archivos, parte de `origin/2.4`, trabaja y rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR; resuelve tú los choques.
- Para lo que se ve con texto grande, usa Mobbin como referencia si dudas del diseño.
- Textos nuevos en todos los idiomas, en español neutro latinoamericano para es-419.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción (gateway, panel, Supabase, CloudKit, APNs) ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en semi: las recomendaciones se dan por buenas. Se discuten en el PR. Los cinco puntos siguen vigentes en
> `origin/2.4` al 22-dic (medido en el código); el PR de la boleta al céntimo ya está mergeado y trae sus dos tickets.

**D1 · ¿Quién enciende el ojo en Compartido?** → El mismo ajuste del Panel, bajado por `\.amountsHidden` al contenido de la lista.
Por qué: es la regla de `AmountPrivacy`. Alternativa descartada: un ojo propio en Compartido; nadie lo pidió.

**D2 · ¿Y en «solo grupos»?** → Ahí no se oculta nada, tampoco la frase de la mascota.
Por qué: esa pantalla no tiene Panel ni ojo, y quien ocultó los montos antes de cambiar no podría volver a verlos.

**D3 · ¿El detalle de una persona o de un grupo?** → Sigue enseñando los montos.
Por qué: regla escrita del Panel: «abrir el detalle de algo es pedir verlo».

**D4 · ¿Qué lleva «≈» en el aviso de presupuesto?** → Lo gastado y el límite, cada uno con el umbral del 5 % de su propia cifra.
Por qué: es la regla de la fila de Presupuestos. No cambia el resto de avisos.

**D5 · ¿Cómo se apila la fila de la boleta?** → `AdaptiveRowStack`: a tamaño normal, igual; a tamaños de accesibilidad, el control baja.
Por qué: es la regla de `swiftui-ds.md`.

**D6 · ¿Qué registro de un préstamo con fecha futura mueve el saldo?** → Los que ya están en una cuenta que suma, con una sola
pieza (`PrestamosEnFlujo.fechados`) para los dos motores. El pago cuenta entonces como hecho: su regreso se espera y su abono salda.
Por qué: así nada se cuenta doble. Si el dinero aún espera en la Bandeja, no se proyecta (como hasta hoy).
Alternativa descartada: proyectar todo lo suprimido; metería la parte de los gastos de grupo, que ya se cuenta aparte.

**D7 · ¿Con qué nombre sale en el detalle del mes?** → El mismo que ya tiene un préstamo hecho («Parte de gastos de grupo que no
es tuya»), para que no cambie de nombre el día en que pasa. El nombre no es bueno: ticket `loans-show-as-group-expense-share-in-month-detail`.

**D8 · Tamaño** → Un solo PR: unos 12 archivos de código, dentro de las 2 h.
