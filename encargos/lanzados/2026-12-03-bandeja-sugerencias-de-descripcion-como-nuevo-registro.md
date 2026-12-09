Yala
# Bandeja: mostrar las sugerencias de descripción como chips al editar un pendiente, igual que en Nuevo registro, y destrabar el PR del lote de la Bandeja
---
toca: Yala/App/Views/Inbox/, Yala/App/Logic/BandejaPlanificadoMatchLogic.swift, Yala/Services/DraftService.swift, Yala/Seed/DevSeedDrafts.swift, Yala/Utils/L10n.swift, Yala/App/Logic/DescriptionSuggestionLogic.swift, YalaTests/BandejaSugerenciasChips/, tickets/backlog/2026-12-03-bandeja-sugerencias-de-descripcion-como-nuevo-registro.md, tickets/done/2026-12-03-bandeja-sugerencias-de-descripcion-como-nuevo-registro.md
esfuerzo: high
cierre: cierra-sola
---

## Contexto
Pedido de Jürgen (3-dic, 1:34 p. m., con una captura de Nuevo registro): en Nuevo registro, al escribir la descripción («Junta:») aparecen debajo, en una fila horizontal de chips, las descripciones que ya usó antes («Junta: Reserva Campo», «Junta: Adelanto Parrillero»…). Quiere lo mismo en la Bandeja, al editar un pendiente: que se vean los chips de sugerencia para llenar más rápido la descripción, la categoría y la cuenta.
Lo que ya existe en `origin/2.3.1`:
- Nuevo registro: `DescriptionSuggestionLogic` (índice de descripciones anteriores, ordenadas por empiezan-por, más usadas, más recientes), `NewTransactionView.descriptionSuggestionsRow` / `descriptionSuggestionChips` y `NewTransactionViewModel.applyDescriptionSuggestion`.
- Hoja de edición de un pendiente: `Yala/App/Views/Inbox/InboxDraftEditSheet.swift`, que hoy solo sugiere la subcategoría por la memoria de comercios, sin chips.
- El PR de la Bandeja del lote L09 (`Bandeja: emparejar por importe, asociar un pago ya hecho y sugerir al escribir`, rama `encargo/2026-12-03-bandeja-emparejar-y-sugerir`, base `2.3.1`) YA agrega la sugerencia en vivo al escribir (`InboxLiveSuggestionLogic`, 350 ms después de la última tecla, subcategoría y cuenta de los registros con la misma descripción), pero en silencio: no muestra ninguna sugerencia a la vista. Ese PR está abierto con conflictos (estado DIRTY). Esta sesión parte de él.
Versión de trabajo: **2.3.1**. Base `origin/2.3.1`; el PR va con destino `2.3.1`. NADA entra en `2.3` ni en `1.0`.

## Qué se pide
1. Primero destraba el PR del lote L09: rebasea su rama sobre `origin/2.3.1`, resuelve los conflictos conservando lo de ambos lados, deja los tests en verde y mergéalo con el flujo normal (tests y coverage-index; turno de merge corto). Si otra sesión ya lo mergeó o lo rehízo, parte de lo que haya en `origin/2.3.1`. Si algo de ese PR contradice este encargo, gana este y lo anotas en el cierre.
2. Luego, en la hoja de edición de un pendiente de la Bandeja, muestra bajo el campo de descripción la misma fila de chips que Nuevo registro, con el mismo orden y las mismas reglas (reutiliza `DescriptionSuggestionLogic` y el mismo componente de chips: extrae a un componente compartido si hace falta, sin duplicar la lógica ni cambiar cómo se ve Nuevo registro).
   - Al tocar un chip: pone esa descripción y dispara la sugerencia de subcategoría y cuenta del PR L09 (misma regla: no pisa una subcategoría elegida a mano ni la cuenta con la que llegó el pendiente por Apple Pay, aviso o correo del banco).
   - Solo del mismo lado (gasto o ingreso) que el pendiente. Sin chips si no hay coincidencias.
   - Índice armado una vez al abrir la hoja, sin frenar la escritura (mídelo con un pendiente en una cuenta con muchos registros).
   - Accesibilidad: misma etiqueta que en Nuevo registro (`L10n.Transaction.descriptionSuggestions`) y probada con Dynamic Type grande.
3. Casos de prueba de lógica (los chips salen y se ordenan igual que en Nuevo registro; chip aplicado = misma descripción y mismas sugerencias; transferencias y ajustes de saldo nunca salen) y un caso de interfaz con capturas `capturas/antes.png` y `capturas/despues.png` en el worktree (lista esas rutas en el cierre). Pruebas dentro de la subcarpeta `YalaTests/BandejaSugerenciasChips/`.
4. Textos nuevos, si los hay, en español neutro latinoamericano y con todas las localizaciones de la app.

## Cómo trabajar
- Primero lee en el tablero la card de «Nuevo registro: sugerencias de descripción» (2.3) y las cards del lote L09 de la Bandeja; lo que ya esté resuelto en el código, ciérralo con evidencia sin reescribirlo.
- Pruébate sola al máximo, como en /barrido-qa: simulador, tests y capturas. Permiso explícito para un segundo simulador (tope: 2 en la Max, 1 en la Mini) o el iPhone 14 por DeviceMCP con su candado. Solo pasa a «in qa» a nombre de Jürgen lo que sí o sí necesita un iPhone real, con un guion corto.
- Presupuesto de pruebas de interfaz: solo las que toca el cambio y la suite completa una vez al final; si una falla 2 veces por timeout, anótala como inestable; tope de 30 min en pruebas de interfaz; antes de compilar mira la carga de la máquina.
- Todo ticket tiene card: crea o enlaza la card de este ticket (asignada a frank, versión 2.3.1, `cierra-sola`) y las de los hallazgos nuevos.
- Commits y PR sin firma de IA. No toques los `.ckdb` sin commitear de ~/Yala.
- Si aparece una decisión vital, déjala como card «Espera decisión» a nombre de Jürgen según el modo de la sesión.

## Cierre
Cierra sola con /cerrar-total cuando el trabajo esté completo. Incluye las secciones «Saltado o asumido sin preguntar» y «Decidido sin consultar», las capturas antes y después y una Página con el resumen.

## Paso 0 — decisiones (resueltas en semi, sin consulta: menores y reversibles)

1. **PR del lote L09.** Rebase sobre `origin/2.3.1` (estaba DIRTY por la capa de IA liviana, ya mergeada). Conflictos de «ambos añaden»: se conservan los dos lados. En el emparejador, la pareja que dijo la IA sigue ganando desempates por delante del importe (`isBetter`), y el intercambio por importe (`improvedBySwaps`) tampoco la deshace. Las dos semillas (`-uitest-bandeja-ia-apple` y `-uitest-inbox-apple-pair`) conviven.
2. **Esta sesión parte del L09 rebasado**, no de 2.3.1 a secas: su PR se mergea primero y el de los chips se rebasa encima.
3. **Componente compartido**: la fila de chips sale de `NewTransactionView` a `Yala/App/Views/Shared/DescriptionSuggestionChipsRow.swift`, con los mismos identificadores en Nuevo registro (nada cambia a la vista). Fuera del `toca:` (`NewTransactionView.swift` y la carpeta `Shared/`), pero lo autoriza el propio encargo y ninguna sesión ni PR abierto los tiene.
4. **Cuándo salen en la Bandeja**: con el campo de descripción enfocado y algo que sugerir (igual que en Nuevo registro), solo en un pendiente (`initialStatus == .pending`), del lado del pendiente (gasto o ingreso). Tras elegir uno, no salen más mientras la descripción siga siendo ese texto.
5. **Índice**: una lectura al abrir, la misma que ya hacía L09 para la memoria de cuentas (1.500 registros con descripción); el índice de chips usa los 1.000 más recientes, como Nuevo registro. La memoria de cuentas sigue solo para pendientes sin cuenta.
6. **Al tocar un chip**: pone el texto y aplica en el acto la sugerencia del L09 (sin esperar los 350 ms). Si la memoria de comercios no conoce esa descripción, la subcategoría sale del acuerdo de tus registros con ese mismo texto (`DescriptionAutofillLogic`, la regla de Nuevo registro), con la misma regla de no pisar lo elegido a mano. Motivo: los chips vienen de tus registros, y la memoria de comercios solo aprende de la Bandeja y la voz; sin esto, elegir «Junta: Reserva Campo» casi nunca llenaría la categoría, que es lo que pidió Jürgen.
7. **Textos nuevos**: ninguno (se reutiliza `L10n.Transaction.descriptionSuggestions`).
8. **Pruebas**: unitarias en `YalaTests/BandejaSugerenciasChips/`; la de interfaz en `YalaUITests/BandejaSugerenciasChips/` (no puede vivir en `YalaTests`). Capturas con la misma prueba en la base y en el árbol.
