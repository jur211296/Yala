Yala
# Pulido 2.3: tarjeta y widget de Presupuestos, saludo del paso 1 con texto grande, «≈ S/» y cursor del monto en Nuevo registro, y regla de SwiftUI
---
toca: Yala/App/Views/Panel/PanelView.swift,Yala/App/Logic/SetupDeckLogic.swift,Yala/App/Views/Transactions/NewTransactionView.swift,Yala/App/Views/Panel/BudgetsWidget.swift,Yala/App/Views/Panel/BudgetWidgetRow.swift,YalaWidgets/Widgets/BudgetsWidget.swift,YalaWidgets/Resources/de.lproj/Localizable.strings,YalaWidgets/Resources/en-GB.lproj/Localizable.strings,YalaWidgets/Resources/en.lproj/Localizable.strings,YalaWidgets/Resources/es-419.lproj/Localizable.strings,YalaWidgets/Resources/es-AR.lproj/Localizable.strings,YalaWidgets/Resources/es-ES.lproj/Localizable.strings,YalaWidgets/Resources/es.lproj/Localizable.strings,YalaWidgets/Resources/fr.lproj/Localizable.strings,YalaWidgets/Resources/it.lproj/Localizable.strings,YalaWidgets/Resources/ja.lproj/Localizable.strings,YalaWidgets/Resources/nl.lproj/Localizable.strings,YalaWidgets/Resources/pl.lproj/Localizable.strings,YalaWidgets/Resources/pt-BR.lproj/Localizable.strings,YalaWidgets/Resources/pt-PT.lproj/Localizable.strings,YalaWidgets/Resources/pt.lproj/Localizable.strings,YalaWidgets/Resources/zh-Hans.lproj/Localizable.strings,.claude/rules/swiftui-ds.md,Yala/Utils/AmountInputHelper.swift,YalaTests/Finde23PulidoPresupuestosYTextos/,YalaUITests/Finde23PulidoPresupuestosYTextos/,tickets/backlog/2026-11-27-finde-pulido-presupuestos-y-textos.md,tickets/done/2026-11-27-finde-pulido-presupuestos-y-textos.md
esfuerzo: high
cierre: cierra-sola
release: no
pruebas-ui: si
depende: Yala/ci-ui-rojo-y-testflight-2-3-build-12
---

Decisión de Jürgen (27-nov-2026, 18:32 Lima; t2026u): encolar este fin de semana, después del TestFlight de la build 12, los lotes del resumen de las 18:00 (eficiencia, pulido de Presupuestos y textos, cuenta y gateway) para lanzar 2.3 el lunes sin cards de 2.3 abiertas. Este es uno de esos lotes; las zonas de código están repartidas para no chocar con los lotes ya encolados.

## Contexto
Cinco puntos que las sesiones dejaron anotados (títulos exactos en el tablero de Yala 2.3):
1. **Tarjeta de Presupuestos del Panel:** sale con el borde superior cortado y «Elegir cuáles» al ras del fondo (visto en el pulido de textos de Primeros pasos, PR #1185, y ya pasaba antes). Archivos: `Yala/App/Views/Panel/BudgetsWidget.swift`, `BudgetWidgetRow.swift`.
2. **Widget pequeño de Presupuestos:** «Te pasaste por S/ 846....» se corta con cuatro puntos (`YalaWidgets/Widgets/BudgetsWidget.swift`, clave `widget.budgets.over`).
3. **Saludo del paso 1 con texto al máximo:** ocupa media pantalla y empuja el mazo de Primeros pasos hacia abajo (barrido QA antes de la build 11, PR #1187). Archivos: `Yala/App/Views/Panel/PanelView.swift` (bloque del saludo y el mazo) y `Yala/App/Logic/SetupDeckLogic.swift` (`PrimerosPasosGreetingLogic`).
4. **«≈ S/ …» de Nuevo registro** se alinea con la línea de base de la fila: el revisor pidió mirarlo con otra moneda (PR #1178). Archivo: `Yala/App/Views/Transactions/NewTransactionView.swift` (estimado junto al monto).
5. **Regla de SwiftUI:** que un modificador se ponga o se quite según un estado rehace la vista que envuelve y le borra lo que se estaba escribiendo (también al cambiar de variante del fondo de pantalla). Quedó en el ticket del PR #1211; falta llevarlo a `.claude/rules/swiftui-ds.md`.

6. **Cursor del monto que retrocede al llegar a miles** (Jürgen, 28-nov 17:00 Lima, en su iPhone con TestFlight, t2056u): en Nuevo gasto, al escribir el 4.º dígito aparece la coma de miles («1,049») y el cursor queda un espacio atrás (antes del último dígito), así que el siguiente dígito cae en el lugar equivocado y arruina escribir montos altos rápido. Causa medida en `origin/2.3`: el `TextField` del monto en `NewTransactionView.swift` (`text: $viewModel.amountString, selection: $amountSelection`) reescribe el texto con separadores (`AmountInputHelper.formatWithGrouping` / filtrado en `onChange(of: viewModel.amountString)`) sin mover la selección junto con el texto.

## Qué se pide
1. Antes de cada punto, comprueba en `origin/2.3` que sigue pasando (captura de antes). Si ya está resuelto, anótalo como «ya estaba hecho» con la evidencia y mueve su card a done.
2. **Tarjeta de Presupuestos:** borde superior completo y «Elegir cuáles» con su margen inferior del sistema de diseño, con texto normal y con texto grande.
3. **Widget pequeño:** que el monto excedido no se corte con «....»: texto que quepa (por ejemplo, monto abreviado o texto más corto). Si cambias el texto, cambia los 16 idiomas de `YalaWidgets/Resources/` con traducción revisada. Comprueba también el widget mediano.
4. **Saludo del paso 1 con texto al máximo:** que el saludo no se coma media pantalla (por ejemplo, limitando su crecimiento o reduciéndolo con tamaños de accesibilidad) y que el mazo quede visible sin hacer scroll en el iPhone SE (3.ª gen) con accessibility-extra-extra-extra-large. Sin cambiar el aspecto con texto normal.
5. **«≈ S/»:** mírala con USD, EUR y una moneda de símbolo largo, con texto normal y grande. Si la alineación se ve mal, arréglala; si se ve bien, déjalo con captura.
6. **Regla de SwiftUI:** añade en `.claude/rules/swiftui-ds.md` la regla corta (qué pasa, cómo evitarlo: un modificador fijo con valor condicional o un `if` fuera del contenedor de lo editable) con el ejemplo del PR #1211. Si ves en los archivos de este `toca:` un caso que borra lo escrito, arréglalo; los demás, anótalos en el cierre.
7. XCUITest o snapshot en `YalaUITests/Finde23PulidoPresupuestosYTextos/` para los puntos 2 a 5 y 8; capturas de antes y después.
8. **Cursor del monto:** al escribir dígitos seguidos (1, 0, 4, 9, 5, 0, 0…) el cursor queda siempre al final y el monto sale como se tecleó (p. ej. 1,049,500), también al borrar, al poner decimales y con otra moneda (USD y PEN). Al reformatear, recoloca la selección contando dígitos (no caracteres) desde el final. Si el mismo patrón está en el monto de transferencias (`TransferAmountInputView`), anótalo en el cierre, no lo toques. Prueba unitaria de la recolocación en `YalaTests/Finde23PulidoPresupuestosYTextos/` y XCUITest que teclea 1049500 en la misma subcarpeta de UI.
9. Crea `tickets/backlog/2026-11-27-finde-pulido-presupuestos-y-textos.md` con lo hecho y muévelo a `tickets/done/` al cerrar; actualiza `docs/TICKETS.md` al final, después de rebasear.

## Cómo trabajar
- Este encargo corre **después** de la subida a TestFlight de la build 12 (`depende:` en la cabecera). Arranca sobre `origin/2.3` actualizado, en tu worktree. Dependencias: la sesión arranca ya sobre la rama base, sin esperar CI ni merge del PR anterior; justo antes de abrir el PR, `git fetch` y un solo rebase sobre `origin/2.3`, y build y simulador una vez después. Solo si dos sesiones tocan el mismo archivo o una necesita el código de la otra, la segunda espera el merge.
- Antes de cada arreglo, comprueba en `origin/2.3` que el problema sigue ahí (desde que se anotó entraron muchos PR). Si ya está resuelto, no lo toques: anótalo en el cierre como «ya estaba hecho» con la evidencia y mueve su card a done.
- Pipeline serial: limpiar (simuladores muertos, DerivedData y cachés de worktrees cerrados), build `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, pruebas, apagarlo y limpiarlo.
- Presupuesto de pruebas de interfaz:
  - Corre solo las pruebas que toca el cambio; la suite completa, una sola vez al final.
  - Si una prueba falla 2 veces por timeout, anótala como inestable en el cierre y sigue.
  - Tope total de 30 min en pruebas de interfaz; al llegar, checkpoint o pregunta según el modo.
  - Ninguna espera de más de 3 min sin escribir avance (qué corre, cuánto lleva).
  - Antes de compilar en iOS mira la carga: si otra sesión compila en la misma máquina y la carga pasa los núcleos, espera en tramos cortos con aviso, no en paralelo.
- **Dispositivos:** en la Mini, un solo simulador. Tienes permiso explícito para usar un segundo simulador en la Max (además del de otra sesión; tope 2 allí) si lo necesitas, o el **iPhone 14** («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP. El iPhone tiene candado de flota (ADR-132): si sale «el iPhone 14 está ocupado por …», sigue con un simulador y no reintentes en bucle (`python3 ~/.claude/hooks/candado_dispositivo.py estado` para ver quién lo tiene).
- Sin cambios de esquema de SwiftData, CloudKit ni Supabase; si crees que hace falta uno, es pregunta vital para Jürgen.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Modelo: Opus. Fable está prohibido en este encargo.
- Cards del tablero de Yala 2.3: búscalas por título con `tablero listar --proyecto yala --version 2.3 --buscar "<texto>"`; al terminar, muévelas a «in qa» con nota del PR (o a done si ya estaban hechas).

## Qué NO hay que tocar
- Nada fuera de `toca:`. Si un arreglo pide otro archivo, anótalo en el cierre como pendiente y sigue con lo demás.
- No cambies el aspecto con el tamaño de texto normal salvo lo que pide cada punto.
- Ni `Yala/App/Theme/ViewModifiers.swift` ni `Yala/App/ContentView.swift` ni los `Localizable.strings` de la app: los cambian otros lotes encolados.
- No cambies textos de la app (solo los del widget si hace falta).

## Cierre
- Antes y después de cada punto, con texto normal y al máximo en un **artifact visual de Claude** enlazado en el cierre. Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.
- Base 2.3, un solo PR, **sin firma de IA en commits ni PR** (el hook la rechaza), con auto-merge activado; cierra sin quedarte esperando: los conflictos los relanza el vigía.
- Lo vital, según el modo fijado al arrancar: en semiautónomo preguntas y esperas con la sesión viva; en nocturno dejas un checkpoint recuperable y una card «Espera decisión» para Jürgen, sin mergear ni subir lo incompleto. Lo menor, con la opción recomendada, en «Decidido sin consultar».
- Cierre autónomo con `/cerrar-total` cuando el trabajo esté completo y el modo lo permita, con «Saltado o asumido sin preguntar» y «Decidido sin consultar», cada uno con su motivo o «Nada», y el link del artifact. `BLOQUEANTE:` solo si algo de verdad no puede seguir sin Jürgen. Español neutro latinoamericano.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, sesión nocturna): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Qué «widget pequeño» corta «Te pasaste por S/ 846....»?** → La tarjeta pequeña de Presupuestos del **Panel** (`Yala/App/Views/Panel/BudgetsWidget.swift`, fila `smallBudgetRow`), no el widget de la pantalla de inicio.
Por qué: el widget de inicio solo tiene tamaños mediano y grande (`supportedFamilies([.systemMedium, .systemLarge])`) y su monto va con `.fixedSize()`; el PR del pulido de Primeros pasos lo anotó como «la fila del widget pequeño» del Panel. Alternativa descartada: tocar `widget.budgets.over` en los 16 idiomas del widget sin que ese texto se corte.

**D2 · ¿Cómo cabe el monto excedido sin cambiar textos de la app?** → Sin tocar textos: el rótulo («Te pasaste por» / «Te quedan») y el monto pasan a dos líneas cuando no caben en una, y el monto nunca se trunca.
Por qué: el encargo prohíbe cambiar los textos de la app y sus `Localizable.strings`; abreviar el monto perdería precisión en una pantalla de dinero. Alternativa descartada: monto abreviado («S/ 847»).

**D3 · ¿Cómo se recoloca el cursor del monto?** → Función pura en `AmountInputHelper` que cuenta lo que queda detrás del cursor sin separadores de miles (dígitos y el decimal) y lo deja con lo mismo detrás tras reformatear; la vista solo traduce la selección a posiciones.
Por qué: es lo que pide el encargo (contar dígitos desde el final) y se prueba sin simulador. Alternativa descartada: mandar siempre el cursor al final (rompe editar en medio).

**D4 · El mismo patrón en otros campos de monto (transferencias, Bandeja, favoritos, Grupos…)** → No se tocan; se anotan en el cierre.
Por qué: fuera del `toca:` del encargo.

**D5 · Si el arreglo del «≈» necesitara `NuevoRegistroB1Pieces.swift` (fuera del `toca:`)** → Se intenta desde `NewTransactionView.swift`; si no basta, se anota como pendiente.

**D6 · Saludo del paso 1 con texto al máximo** → Se topa el tamaño del texto del saludo en los tamaños de accesibilidad (`.dynamicTypeSize(...)` sobre el bloque, que usa estilos de texto), sin cambiar nada a tamaño normal.
Por qué: el encargo lo sugiere y no toca el mazo. Alternativa descartada: quitar el saludo a tamaños grandes (cambia el contenido).

**D7 · Simulador** → La Max, sin otra sesión de Yala viva: «iPhone 17 Pro» y un «iPhone SE (3rd generation)» creado para el punto 3, de uno en uno.
