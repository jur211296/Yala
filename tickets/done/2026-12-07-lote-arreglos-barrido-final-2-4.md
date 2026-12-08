---
id: 2026-12-07-lote-arreglos-barrido-final-2-4
status: done
priority: medium
area: "sign-out, cash-flow, budgets, panel, scheduled-payments"
created: 2026-12-07
updated: 2026-12-07
owner: frank
card: tablero-cerrar-sesion-sin-icloud-que-confirme-qu-pwce
source: "barrido final de 2.3.1 (docs/qa/barrido-2-3-1-final/informe.md, H1-H3) y lote de ajustes 2.3.1; encargo del 7-dic-2026 para 2.4"
---

# Lote de arreglos pequeños del barrido final de 2.3.1, para 2.4

Cinco arreglos en un PR contra `2.4`. Máquina: la Max (iPhone 17 Pro, SE 3.ª gen. y 17 Pro Max, iOS 27.2).

## 1 · Cerrar sesión no se queda en «Quitando tus datos de este dispositivo…» (H1)

**Causa, medida.** La espera a que iCloud confirme lo último (`PrivateSignOutExportGateLogic.awaitConfirmedExport`)
contaba solo los segundos dormidos: cada vuelta costaba 1 s más lo que tardaban el recuento y el hilo principal, y eso no
contaba. Rastro de la app en la Max (`PrivateSignOutExportGate: vueltas=…`, solo en DEBUG): **una sola espera por cierre**,
43-44 vueltas en 45,2-45,9 s de reloj, o sea ~0,04 s de más por vuelta. Los 150+ s de la Mini cuadran con ~2,3 s de más
por vuelta (inferido: no se midió en la Mini), con la máquina cargada y la prueba consultando la pantalla a la vez.

**Arreglo.** El presupuesto de 45 s es ahora el mayor entre lo dormido y el reloj monotónico desde que empezó la espera:
con la máquina cargada el aviso con «Cerrar sesión igualmente» sale a los 45 s de reloj. Nada más cambia: mismo aviso,
misma salida, y nada se borra sin que la persona lo elija. `CloudSessionSignOut.swift` no se tocó. La lectura gruesa del
historial que va antes de la espera no entra en el techo (la mide `2026-12-07-recuento-del-cierre-tarda-en-clasificar-cada-cambio`).

**Pruebas.** `SignOutProgressScreenUITests` 2 de 2 en la Max (78 s y 73 s). **La Mini queda anotada**: esta sesión corre en
la Max. Unitarias en `YalaTests/LoteArreglosBarrido24/` (recuento de 2 s por vuelta: el aviso llega a los 45 s de reloj, no
a los 137); mutante (volver a contar solo lo dormido) en rojo.

## 2 · Flujo de caja y Presupuestos con la letra de accesibilidad más grande (H2)

Con tamaños de accesibilidad (molde de `FinancialScoreCompactCard`): la cabecera de cada grupo y cada fila del plan de
Flujo de caja ponen arriba la marca, el icono y el chevron, y debajo el nombre, de dónde sale y el importe a todo lo ancho
(el nombre llega a 4 líneas); el aviso «3 presupuestos activos en el plan gratis» pone el icono arriba, el texto a todo lo
ancho y «Ver Pro» debajo. A tamaño normal y con XXL, la misma fila de antes.

Capturas en `capturas/2026-12-07-lote-arreglos-barrido-final-2-4/`: antes (las del barrido) y después en el SE y el Pro Max
con el mayor tamaño, más el SE a tamaño normal y con XXL. Con el mayor tamaño los importes se leen enteros («S/ 11,719.62»,
«S/ 2,200.00») y ninguna palabra del aviso se parte. Un nombre de una sola palabra larga («Mantenimiento») sigue cortándose
con guion en el SE: es el corte de iOS para una palabra que no cabe.

**Encontrado:** con **XXL** (no es tamaño de accesibilidad) los importes de cuatro cifras del plan ya salían cortados antes
(«S/ 3,….62»). El encargo pedía XXL igual que hoy: card `tablero-flujo-de-caja-con-letra-xxl-importes-de-fwhm`.

## 3 · Sin nombre propio, el título del Panel en un solo idioma (H3)

Opción menor y reversible: sin nombre (vacío, «Usuario» o el «Usuario/User» del idioma), el título al bajar es el de la
pestaña: «Panel», «パネル», «Painel». Es la clave `tab.panel`, que ya existe en los 16 archivos: no hay texto nuevo. Con
nombre, «Panel de <nombre>» como siempre. El valor guardado no cambia.

**Pruebas.** Unitarias en los 16 idiomas (sin nombre no dice «Usuario»; con nombre, igual que antes) con mutante en rojo
(112 casos); XCUITest `LoteArreglosBarrido24UITests` en inglés, verde; capturas en en, ja y pt-BR.

## 4 · La prueba de «Reusar» un gasto de grupo

Era la prueba: el aviso de guardado tapaba la fila. Detalle en `tickets/done/2026-12-07-reusar-gasto-de-grupo-uitest-rojo-en-2-3-1.md`.
3 de 3 en verde.

## 5 · Partir el cálculo de Resumen: no se hizo

Exige editar `InsightsCalculator.swift`, fuera del `toca:`. Queda `tickets/backlog/2026-12-07-resumen-calculo-por-tramos-2-4.md`
con su card `tablero-resumen-de-estadisticas-partir-su-calcul-hxa0`.
