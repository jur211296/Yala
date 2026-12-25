---
card: YAL-773
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-25
pruebas-ui: si
toca: Yala/App/Views/Planning/ScheduledPaymentRowView.swift, Yala/App/Views/Planning/ScheduledPaymentsListView.swift, Yala/App/Views/Planning/Components/ScheduledPaymentStatusViews.swift, Yala/Utils/CurrencyFormattingHelper.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorLecturaView.swift, Yala/App/Logic/Conciliador/ConciliadorTexto.swift, Yala/App/Logic/PDFPageImport.swift, YalaUITests/DetallesConciliacionBandeja24/DetallesConciliacionBandejaUITests.swift, qa/scripts/bash-variable-pegada.sh, qa/scripts/bash-variable-pegada-test.sh, .claude/rules/ci-qa.md, YalaTests/LoteCincoDetallesChicos/, tickets/done/lote-cinco-detalles-chicos.md
---
# Lote de cinco detalles chicos: «≈» en pagos variables, conciliación en portugués, prueba del SE, gate local y regla del CI

## Contexto

Escrito: 2026-12-25. Jürgen contestó el recordatorio de las 10:00 del 25-dic (t2573u): «Encola lo que recomiendas.» Esta es la segunda recomendación: un lote de cinco detalles chicos, ninguno grave. Card del lote: YAL-773. Corre en paralelo con la sesión de maquetas de la mascota flotante (YAL-771), que no toca estos archivos.

Los cinco salen de cierres del 24-dic, en la bandeja de hallazgos de Frank (`~/Claude/flota/hallazgos/frank.jsonl` en la Max). El `toca:` nombra los archivos probables; confirma en el código dónde vive cada caso y, si está en otro archivo concreto, tócalo y dilo en el cierre (nunca carpetas enteras).

## Qué se pide

1. **Pago planificado de monto variable** (`h-c9f183db47`, `h-690f6f258e`; barrido de 2.4, `tickets/done/barrido-2-4-tras-los-tres-lotes.md`, H2): sale «-≈ S/ 90.00», con el signo delante de la marca, y el total «Te falta pagar» que lo suma va sin «≈». Que el monto estimado se lea en un orden legible y coherente con el resto de la app, y que el total lleve «≈» cuando suma montos estimados. Ya pasa en la 2.3.1 publicada. Mira `ScheduledPaymentRowView.amountText` (usa `isEstimate`) y el total de `ScheduledPaymentsListView` / `ScheduledPaymentStatusViews`. No cambies el significado de «≈» en otros sitios: solo marca una cifra estimada o salida de una tasa aproximada.
2. **Conciliación, tres detalles** (card YAL-770, `h-57633228f7`; cierre de `detalles-conciliacion-y-bandeja`, #1709):
   1. iPhone SE en portugués con letra XXL: en una cuenta, el mes de la barra se corta («Nove…») junto a «Desmarcar todos».
   2. «Seguir con los 6», en «Empieza con tu último mes», llega al borde del botón con letra XXL.
   3. En un PDF con texto, algún nombre de comercio sale con las palabras en otro orden o mezclado con la ciudad («Electro Surco Andina»).
   Sin efecto en montos ni emparejado.
3. **Prueba de interfaz en el iPhone SE** (`h-54eae2b285`): la prueba que registra desde un PDF cae en el iPhone SE porque toca una fila tapada por la barra de abajo; la app responde bien y en el iPhone 17 Pro pasa. Arregla la prueba (por ejemplo, desplazar hasta que la fila se pueda tocar), no la app, salvo que descubras que la fila de verdad no se puede tocar en el SE.
4. **Revisión previa a cada commit** (card YAL-768, `h-ae6f26e389`): `qa/scripts/bash-variable-pegada.sh` solo mira los scripts que Git ya conoce (`git ls-files`), así que un script recién creado sale en verde en local y cae después en GitHub. Le pasó al PR #1700. Suma los scripts sin añadir y no ignorados (`git ls-files --others --exclude-standard`) y agrega un caso en `qa/scripts/bash-variable-pegada-test.sh`.
5. **Regla del CI** (`h-19cf38e8f3`; cierre de `yala-ci-bajo-60-minutos`, #1704): `.claude/rules/ci-qa.md` (hacia la línea 380) dice leer el registro de un job con `gh api --allow-escape-sequences repos/jur211296/Yala/actions/jobs/<id>/logs`, y la versión de `gh` de la Mini no tiene esa opción. Comprueba qué versión hay y cámbiala por una forma que funcione en la Mini (por ejemplo, quitar los códigos de escape con otro medio).

Pruebas nuevas de la app en `YalaTests/LoteCincoDetallesChicos/`. Nota del trabajo en `tickets/done/lote-cinco-detalles-chicos.md`.

## Qué NO hay que tocar

- La posición de la mascota flotante encima del «+» (`GotaVivaSobreElMas`, `BotonMas`, `DesignTokens`): otra sesión prepara maquetas.
- Montos y emparejado de la conciliación, salvo el orden de las palabras del comercio del punto 2.3.
- El modelo y el esfuerzo de lectura de estados de cuenta.
- `gateway/`, `webapp/`, `Web/`. No despliegues nada ni subas a TestFlight.

## Cómo se sabe que está bien

- Un pago planificado de monto variable ya no sale «-≈ S/ 90.00», y «Te falta pagar» lleva «≈» cuando suma estimados (capturas antes y después).
- El mes y el botón de la conciliación se leen enteros en el iPhone SE en portugués y español con letra XXL, y los comercios del PDF de prueba salen en su orden (capturas).
- La prueba de interfaz del PDF pasa en el iPhone SE y en el iPhone 17 Pro.
- Un script nuevo sin añadir, con una variable pegada, sale en rojo en el gate local; `bash-variable-pegada-test.sh` lo comprueba.
- La regla del CI usa un comando que corre con el `gh` de la Mini.
- Pruebas nuevas en verde; PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que cada punto sigue vigente; si alguno ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- La sesión arranca ya sobre `origin/2.4`, sin esperar el CI ni el merge de otro PR; justo antes de abrir tu PR, `git fetch` + un solo rebase sobre `origin/2.4`, y build/simulador una vez después. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».
