---
name: una-linea-fuera-del-toca
description: Un arreglo que pide salir del `toca:` (una línea o pocos ficheros) se consulta con opciones y se aprueba si nadie más los tiene (29-nov, 6-dic, 8-dic-2026 ×3 y 9-dic)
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

Segunda vez, 6-dic-2026 (tirones 2.3.1 · 8): la causa medida de un congelamiento vivía en `PanelView`, `PanelShell` y
`RecordsStandaloneView`, fuera del `toca:`. Pregunté con A (tocar solo esas líneas) y B (ticket); Jürgen contestó en el chat
en minutos «Sí, adelante… amplía tu toca a esos tres archivos». Al final `RecordsStandaloneView` no hizo falta: medir antes
de tocar dejó el cambio en dos. Pregunta por el máximo que podrías necesitar y toca solo lo que la medida pida.

Tercera vez, 8-dic-2026 (Integraciones 2.4, parte 1): quitar filas de Ajustes rompía **pruebas** fuera del `toca:` —ocho
XCUITest que llegaban a su guía por la fila vieja y, que no vi a la primera, tres scans unitarios que leen
`ProfileView.swift`—. Salieron dos consultas en vez de una y las dos se aprobaron (A). **Antes de preguntar, busca las dos
clases de consumidores de lo que quitas: los `accessibilityIdentifier` en `YalaUITests` y el nombre del fichero en
`YalaTests` (los scans leen la fuente)**, y pide todo junto.

Cuarta vez, también el 8-dic-2026 (notificaciones 2.4, parte 1): una prueba vieja de otra área
(`UXAudit22Lote11DecididasUITests`) dejó de ver una fila porque la pantalla nueva la bajó. Ofrecí A (una línea de
desplazamiento en el test) o B (mover la sección y apartarse de la maqueta), con A recomendada; eligió A. Cuando la
alternativa es desviarse del diseño elegido, prefiere tocar la prueba.

Ese mismo día, segunda pregunta del lote: un test de cableado que fija línea a línea el `didReceive` de
`NotificationService` (`NotificationColdLaunchTapTests`) cayó porque el encargo pedía atender ahí los botones del aviso.
Opciones: A actualizar la lista fijada, B quitar los botones; eligió A en el acto. Un pin de source-scan que el propio
encargo obliga a romper se actualiza, no se esquiva.

Quinta vez, 9-dic-2026 (borrado que reaparece, 2.4): emitir un tombstone exigía una función nueva en `CloudSyncEngine.swift`
(el motor solo sabía encolar upserts desde fuera). Pregunté por el bot con A (una función gemela, solo añadir), B (escribir el
outbox a mano, desaconsejada) y C (no hacerlo); contestó en minutos: A, «amplía tu toca solo con ese fichero… sigue sin
esperar más», y él mismo comprobó que ningún PR ni sesión viva lo tenía. Avancé con el ejecutor mientras llegaba y no perdí
nada. **«Solo» es literal**: lo demás fuera del `toca:` (aquí, dos ficheros de cobertura de otras áreas) va anotado como
decisión aparte, no se cuela en la misma aprobación.

Sexta vez, 9-dic-2026 (opción C del borrado en el relevo): el revisor con checklist cazó una expectativa vieja en
`MigrationWorkExecutorTests` que C dejaba en rojo; pregunté A/B y llegó «suma SOLO ese archivo al toca». **Un ticket
nuevo también es un fichero fuera del `toca:`**: el residual que había abierto aparte en `tickets/backlog/` lo fundí en
el ticket del lote (sección «Residual») y su card apunta ahí. Antes de crear un ticket que el encargo no nombra, mételo
en un fichero que el `toca:` ya tenga.

**30-dic-2026 (YAL-875):** otra vez, y con más archivos. Un ticket de la web pedía leer unos interruptores que el iPhone nunca subía a la
nube; hacerlos viajar eran seis archivos de Swift fuera del `toca:`. Jürgen eligió hacerlo entero en el mismo PR (1A) y no abrir otra
card. La respuesta tardó casi cinco horas: con lo demás hecho y probado, la espera no costó trabajo.

**31-dic-2026 (YAL-934): una prueba intermitente ajena que puede frenar el CI de todos se arregla en el PR en curso.** El gate sacó un
rojo que fallaba 7 de 15 veces y venía de otra card. Pregunté con A (la línea que lo causa, aquí) y B (solo ticket); eligió A en minutos
y pidió tres cosas: no cambiar importes, repetir la prueba hasta verla estable y que el ticket entrara ya en `done` en ese mismo PR.
Llegar con el porcentaje de fallos y la causa medida es lo que hizo la respuesta corta.
