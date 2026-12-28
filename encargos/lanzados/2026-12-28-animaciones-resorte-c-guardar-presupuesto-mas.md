Yala
# Animaciones expresivas de 2.4: guardar un gasto, abrir un presupuesto y tocar el +
---
card: YAL-29
escrito: 2026-12-27
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: si
depende: Yala/animaciones-resorte-c-panel-y-periodo, Yala/mascota-escondible-borde-derecho, Yala/lote-guardado-y-tipo-de-cambio
toca: Yala/App/DesignSystem/Movimiento/, Yala/App/Views/Panel/PanelView.swift, Yala/App/Views/Panel/RecentRecordsWidget.swift, Yala/App/Views/Transactions/NewTransactionView.swift, Yala/App/Views/Planning/BudgetsListView.swift, Yala/App/Views/Planning/Components/BudgetProgressBar.swift, Yala/App/Views/Shared/ListDetailSplit.swift, Yala/App/Views/Shared/BotonMas.swift, YalaTests/MovimientoAcciones/, tickets/done/2026-12-27-animaciones-resorte-c-guardar-presupuesto-mas.md
---

## Contexto

Escrito el 2026-12-27. Jürgen contestó ese día las decisiones pendientes de 2.4 (t2581u) y ordenó: «Lanza todo con esas decisiones, encólalo y también encóla lo demás que tengas de hallazgos y que tengas listo para lanzar. Armemos una cola larga y al final de todo pongamos un barrido y una subida a test flight» (t2582u).

Depende de `Yala/animaciones-resorte-c-panel-y-periodo`. Si su PR todavía está abierto y necesitas su código, parte de su rama `encargo/2026-12-27-animaciones-resorte-c-panel-y-periodo` y rebasa una sola vez sobre `origin/2.4` antes de abrir el tuyo. No esperes su CI ni su merge.

Jürgen eligió la opción **C completa** (expresiva) para las animaciones de resorte (YAL-29, t2581u-5). No es la B.
- Propuesta: `tickets/done/maquetas-animaciones-resorte.md` (PR #1721). Artifact: https://claude.ai/artifact/JjKMQbPGTPNmuqp92jAmBq. Video de referencia: https://x.com/salungprastyo/status/2113100863304855896. La maqueta (parche y capturas) está en la Mini, en `~/Claude/entregas/Yala--maquetas-animaciones-resorte/`. Si corres en la otra máquina, léela por `ssh mini` o cópiala a tu carpeta temporal. Es solo referencia: no subas el parche de la maqueta.
- C: abrir el Panel en cascada desde más abajo, con desenfoque; guardar un gasto hace que vuele hasta su fila; cambiar de período rueda las cifras dígito a dígito, con más rebote; abrir un presupuesto expande la tarjeta y vuelve; tocar el + hace saltar las opciones; la píldora se mueve en 0,5 s con rebote.
- Con «Reducir movimiento» todo queda como la app de hoy.

Segunda pieza. Lee `tickets/done/2026-12-27-animaciones-resorte-c-panel-y-periodo.md`.

## Qué se pide

1. Guardar un gasto: el gasto vuela hasta su fila en Últimos registros. Si Últimos registros no está a la vista, usa un final discreto y anótalo.
2. Abrir un presupuesto: la tarjeta se expande y vuelve. En la maqueta la transición de zoom no animaba dentro de `ListDetailSplit`; resuélvelo sin romper la navegación. En el iPad sigue en su columna.
3. Tocar el +: las opciones saltan como en C. Conserva el gesto de esconder la mascota que agregó `Yala/mascota-escondible-borde-derecho`.
4. Respeta «Reducir movimiento».
5. Si el iPhone 14 de QA está libre, haz una pasada corta para ver que va fluido; si no, anótalo.
6. Pruebas en `YalaTests/MovimientoAcciones/` y videos cortos. Nota en `tickets/done/2026-12-27-animaciones-resorte-c-guardar-presupuesto-mas.md`.

## Diseño

- **Mobbin (regla de Jürgen del 17-dic):** antes de construir la interfaz, busca en Mobbin cómo resuelven otras apps este mismo patrón y cita de 2 a 4 referencias concretas (app y qué tomas de cada una) en el artifact de cierre.
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas).
- Textos nuevos en español neutro latinoamericano y en los 16 idiomas, en su propio bloque. El catálogo de textos (`Yala/Resources`) no se reserva.

## Qué NO hay que tocar

- No cambies cómo se guarda un gasto ni la navegación del iPad.
- No mezcles con la opción B.
- No toques el borrador #1695 ni `docs/propuestas/postulacion-tienda-chatgpt/`.
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cómo se sabe que está bien

- Los tres momentos se ven como C y respetan «Reducir movimiento».
- Guardar, abrir presupuestos y el + siguen funcionando.
- Pruebas de `YalaTests/MovimientoAcciones/` en verde.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. No esperes el CI ni el merge de ningún otro PR. Justo antes de abrir tu PR, `git fetch` y un solo rebase sobre `origin/2.4`, y build/simulador una vez después.
- Confirma primero que cada punto sigue vigente en `origin/2.4`; si alguno ya está resuelto, no lo rehagas y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (ni Co-Authored-By de IA); el hook la rechaza.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- **Simuladores:** tienes permiso explícito para usar un segundo simulador si lo necesitas (tope: 2 simuladores en la Max y 1 en la Mini) o el iPhone 14 de QA (UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado: si está ocupado, sigue con otra cosa o con un simulador. En el iPhone 14 solo Debug-Dev con `test@yala-app.pe`; nunca datos reales, producción ni el iPhone personal de Jürgen. Apaga y limpia los simuladores que enciendas.
- Al lanzar y al cerrar, borra sin preguntar el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. El cierre lo enlaza.

## Cierre

Modo `cierra-sola`: con el trabajo completo, termina con `/cerrar-total`, deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Si en modo nocturno surge algo vital, preserva el trabajo con checkpoint recuperable y deja la card en «Espera decisión», sin dar por completo lo incompleto. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en semi, sin nadie delante: son menores y reversibles, y las recomendaciones se dan por buenas. Se discuten en el PR.

**D0 · ¿Cabe en un PR?** → Sí: tres piezas nuevas en `Movimiento/` y sus enganches en las vistas del `toca:`.

**D1 · ¿De qué base sale?** → De la rama del PR #1741 (la primera pieza), que seguía abierto. Rebase único sobre `origin/2.4` antes del PR.

**D2 · ¿Cuándo vuela el gasto?** → Al tocar «Aceptar» en «Gasto guardado», que es cuando la hoja baja y se ve el Panel. Vale igual para un ingreso y para la pata que sale de una transferencia.
Por qué: antes de «Aceptar» el Panel está tapado. No cambia nada de cómo se guarda: se lee el registro que el formulario ya tiene.

**D3 · ¿A qué fila?** → A la del propio registro, esté en el puesto que esté. Si no está entre las cinco, no se ve entera o se guardó desde otra pantalla, final discreto: el gasto baja un poco y se desvanece con la hoja.
Por qué: la maqueta iba siempre a la primera fila, y un gasto con fecha pasada no cae ahí. Alternativa descartada: desplazar el Panel hasta la fila, que mueve la pantalla sin pedirlo.

**D4 · ¿Cómo se evita que se vean dos textos al llegar?** → Lo que vuela es la misma fila de Últimos registros, no un dibujo parecido.
Por qué: en la maqueta el nombre se veía doble un instante.

**D5 · ¿Quién mueve el gasto?** → Core Animation, en una ventana propia que no recoge toques.
Por qué: al cerrarse la hoja el Panel recalcula en el hilo principal, y una animación de SwiftUI se pararía a mitad del vuelo.

**D6 · El «+»: ¿la hoja o también el abanico?** → La hoja del toque, como en la maqueta. El abanico de mantener pulsado y la mascota escondible no se tocan.

**D7 · El presupuesto: ¿pantalla completa como la maqueta?** → No: se queda en su pila, con la barra de pestañas y el gesto de volver.
Por qué: «sin romper la navegación». En ventana ancha no hay expansión: se abre en su columna, como hoy.
