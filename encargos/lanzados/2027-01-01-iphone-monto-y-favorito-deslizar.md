Yala
# Sumar y restar en el monto con + y − sobre el teclado, y registrar un favorito deslizando la fila en el iPhone
---
card: YAL-940
escrito: 2026-12-30
cierre: cierra-sola
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/devoluciones-e-mi-parte-iphone
toca: Yala/App/Views/Transactions/NewTransactionView.swift, Yala/App/Logic/MontoConSignos/MontoConSignosLogic.swift, Yala/App/Views/Favorites/FavoritesListView.swift, Yala/App/Views/Favorites/FavoriteRowView.swift, Yala/Utils/L10n+MontoYFavorito.swift, YalaTests/MontoYFavoritoIphone/, YalaUITests/MontoYFavoritoIphone/, tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md, tickets/backlog/2026-12-30-monto-y-favorito-iphone.md, tickets/done/2026-12-30-monto-y-favorito-iphone.md
---

## Contexto

Escrito el: 2026-12-30. Trabaja sobre `origin/2.4`; es para la versión 2.4 y el PR va a la rama `2.4`. Card YAL-940.

La auditoría de paridad entre el iPhone y Yala web encontró cosas que hoy solo se pueden hacer en la web. La sesión «Llevar al iPhone importar eligiendo columnas, y revisar la captura de la web» (card de origen, PR #1820) implementó importar eligiendo columnas y dejó cuatro propuestas de diseño en https://claude.ai/artifact/7aovhHYYKuUzvDG1bpucmz. El ticket `tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md` describe cada diferencia.

Jürgen eligió el 30-dic-2026 (decisión registrada 01MB4QSVY0VZXGY2SE67SBFPAB):

- **NUEVO-15 Sumar y restar en el monto: opción A, una fila con + y − sobre el teclado.** El teclado sigue siendo el del iPhone; encima salen los dos signos y el resultado. Solo suma y resta, como la web.
- **NUEVO-36 Registrar un favorito en un toque: opción B, deslizar la fila.** Deslizas la fila y aparece «Registrar». Jürgen eligió esta y no el botón recomendado: implementa el deslizamiento.

Hoy en el iPhone:
- NUEVO-15: el monto de Nuevo registro solo acepta un número. En la web se escribe «12+8.50» y se guarda 20.50 (`webapp/src/client/app/importe.ts`, `webapp/src/client/app/Apuntar.tsx`). La calculadora que ya existe en la app es la del saldo de una cuenta, no la de esta hoja. En `NewTransactionView.swift`, con el teclado abierto ya hay una barra encima del teclado (`keyboardSaveBar`, la fila Hoy · Cuenta · # y los botones «Agregar otro» y «Guardar»).
- NUEVO-36: tocar un favorito rellena el formulario y hay que guardar. En la web, «Registrar ahora» lo guarda desde la lista (`webapp/src/client/app/Favoritos.tsx`). `FavoritesListView.swift` es una `List` nativa que ya tiene deslizar para borrar y reordenar.

Esta sesión espera a «Mostrar «Mi parte» en los gastos con devoluciones del iPhone», que también cambia `NewTransactionView.swift`. Lee su PR antes de empezar.

## Qué se pide

1. **NUEVO-15 · Sumar y restar en el monto.**
   - Cuando el monto de Nuevo registro tiene el teclado abierto, muestra una fila con **+** y **−** sobre el teclado, junto a la barra que ya existe, sin tapar los chips ni «Guardar». Si no se usa, no estorba.
   - Tocar + o − agrega el signo después del número escrito. Se ve la cuenta («12+8.50») y el resultado («= S/ 20.50»). Al guardar, se guarda el resultado, con los mismos redondeos y decimales que un monto normal.
   - Mismas reglas que la web: mira cómo `webapp/src/client/app/importe.ts` trata signos seguidos, un signo al final, restas que dan negativo o cero, y separadores decimales. Un resultado que no se puede guardar (negativo o cero) no deja guardar y lo dice con claridad.
   - Se conservan el teclado, el dictado del sistema, el cursor del monto y el formato de miles como hoy. No hagas un teclado propio.
   - Aplica en gasto e ingreso de Nuevo registro. Si editar un registro usa el mismo campo, que funcione igual. Si algún otro campo de monto del iPhone tiene el mismo caso, anótalo en el PR sin cambiarlo.
   - La lógica del cálculo va en `Yala/App/Logic/MontoConSignos/MontoConSignosLogic.swift`, para probarla sin vistas.

2. **NUEVO-36 · Registrar un favorito deslizando la fila.**
   - En la lista de Favoritos, deslizar la fila de un favorito **que tiene monto y cuenta** muestra la acción «Registrar», que lo guarda directo como lo hace «Registrar ahora» en la web (misma fecha de hoy, misma cuenta, categoría y monto del favorito).
   - Después de registrar, un aviso breve «<favorito>, <monto> registrado» con **«Deshacer»**, que borra ese registro.
   - Los favoritos sin monto o sin cuenta no muestran la acción: siguen abriendo el formulario, como hoy.
   - Tocar la fila sigue haciendo lo de hoy. El deslizar para borrar y el reordenar que ya existen siguen funcionando; pon «Registrar» del lado que no choque con ellos.
   - Como casi nadie descubre un gesto sin ayuda, deja una pista discreta la primera vez (por ejemplo, un texto corto bajo el título o un leve movimiento de la primera fila una sola vez). Elige lo más coherente con la app y anótalo en el PR.
   - VoiceOver: la acción también está disponible como acción de accesibilidad de la fila.

3. **Diseño y textos.** Usa Mobbin como referencia (montos y envíos; listas con acciones al deslizar). Antes de diseñar, mira también `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas); cita las referencias en el PR. Si no tienes el conector de Mobbin, usa sus páginas públicas. Textos nuevos en español neutro latinoamericano, traducidos a los 16 idiomas, en un archivo de textos propio del área o en `Yala/Utils/L10n+MontoYFavorito.swift`.

4. **Pruebas.** Nuevas en `YalaTests/MontoYFavoritoIphone/`: «12+8.50» da 20.50; restas; signos seguidos o al final; resultado negativo o cero; separador decimal con coma y con punto; favorito con monto y cuenta se registra y «Deshacer» lo borra; favorito sin monto o sin cuenta no ofrece la acción. Interfaz en `YalaUITests/MontoYFavoritoIphone/`: la fila de + y − aparece con el teclado del monto y guardar deja el resultado; deslizar un favorito y registrar. Corre también las pruebas existentes de Nuevo registro y de Favoritos. Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA por DeviceMCP: tope de 2 simuladores en la Max y 1 en la Mini. Si el iPhone 14 está ocupado, usa un simulador o sigue con otra cosa. Si compilas iOS: limpia los simuladores muertos y el DerivedData y las cachés de XcodeBuildMCP de worktrees cerrados; compila con `xcodebuild -jobs 2` sin simulador encendido; enciende un simulador; corre las pruebas; apágalo y límpialo. No solapes compilación, simulador y pruebas de interfaz. Corre solo las pruebas de interfaz que toca el cambio, con un tope de 30 minutos. Deja capturas de antes y después en `capturas/monto-y-favorito-iphone/`.

5. **Entrega.** Arranca ya sobre `origin/2.4` y trabaja en ella. No esperes el CI ni el merge de otros PR. Actualiza tu rama sobre la base una sola vez antes de abrir el PR. Anota en `tickets/backlog/2026-12-29-paridad-a-la-app-registros-2.md` lo hecho de NUEVO-15 y NUEVO-36; ese ticket tiene además NUEVO-49 y NUEVO-58 en otras sesiones: muévelo a `tickets/done/` solo si las cuatro quedaron hechas. Deja tu nota en `tickets/done/2026-12-30-monto-y-favorito-iphone.md`. Abre un solo PR hacia `2.4` con `Part of YAL-940` en el cuerpo y déjalo en integración automática. Commits y PR sin firma de IA (sin Co-Authored-By ni atribuciones a asistentes). Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

6. **Preguntar, no saltar.** Lo ya decidido por Jürgen se aplica sin volver a preguntar. Si algo no se puede hacer como se pide o hace falta una decisión de producto que no esté aquí, pregunta con `preguntar-bot` dando 2 o 3 opciones y tu recomendación.

## Qué NO hay que tocar

- La web (`webapp/`), salvo leerla como referencia.
- Las opciones no elegidas: ni teclado propio, ni calculadora aparte, ni botón en la fila del favorito, ni favoritos en la hoja del botón +.
- El cálculo de devoluciones, «Mi parte» y lo demás que dejaron las sesiones de devoluciones en Nuevo registro.
- No despliegues nada ni apliques SQL. No uses datos reales de usuarios.

## Cómo se sabe que está bien

- En Nuevo registro, con el teclado del monto abierto, hay una fila con + y − sobre el teclado; «12+8.50» muestra 20.50 y guarda 20.50, igual que la web.
- Un resultado negativo o cero no se guarda y se explica.
- Deslizar un favorito con monto y cuenta muestra «Registrar»; al tocarlo queda registrado y el aviso permite deshacerlo. Los favoritos sin monto o sin cuenta no lo ofrecen.
- Borrar deslizando, reordenar y tocar la fila siguen funcionando como hoy.
- Las pruebas nuevas y las existentes relacionadas pasan, y el PR hacia `2.4` quedó abierto.

## Cierre

Cierra la card YAL-940 con `tablero cerrar --evidencia <carpeta>`, con el PR y las capturas. El resumen de cierre incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», cada una con su motivo o «Nada». Di que no hay SQL ni despliegue, si es así. Si compilaste iOS, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen o cuyo PR se integró, y apaga y limpia los simuladores que usaste. Deja el PR abierto con auto-merge y termina con `/cerrar-total`.

## Paso 0

Decidido antes de escribir, sin consultar (todo menor y reversible):

- **Dónde van los signos:** primera fila de la barra que ya existe sobre el teclado, solo con el foco en el monto. A la derecha, el resultado o el motivo por el que no se guarda.
- **Signos seguidos:** tocar otro signo cambia el último, como una calculadora. Pegados en medio («5+-3») no se adivina: no guarda y lo dice, como la web.
- **Al salir del campo** la cuenta se cierra en su resultado; si no se puede guardar, se queda escrita.
- **Favorito sin categoría** (o transferencia sin destino) tampoco ofrece «Registrar»: es la regla de la web.
- **«Registrar» a la derecha y sin deslizamiento completo:** guardar dinero pide un toque a propósito. Borrar sigue a la izquierda.
- **Pista:** una línea sobre la primera fila, en una sola visita.
- **Fuera del `toca:`:** `NewTransactionViewModel.swift` (el monto sale de ahí), `AmountInputHelper.swift` (el cursor), dos vistas nuevas y los textos. Ningún PR abierto los toca.
