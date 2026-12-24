Yala
# Cruce de correo con gastos de grupo planificados y alinear «Ciclo» en Conciliar
---
card: YAL-705
cierre: cierra-sola
esfuerzo: medium
release: no
escrito: 2026-12-22
pruebas-ui: si
toca: Yala/App/Services/InboxPlannedJoin.swift, Yala/App/Services/BandejaIAServicio.swift, Yala/App/Logic/BandejaPlanificadoMatchLogic.swift, Yala/App/Logic/GroupScheduledExpenseTemplateLogic.swift, Yala/App/Views/Inbox/BandejaUnir/InboxPlannedQuestionCard.swift, Yala/App/Views/Inbox/BandejaUnir/BandejaUnirTexto.swift, Yala/App/Views/Groups/GroupExpenseFormView.swift, Yala/App/Views/Accounts/Conciliador/ConciliadorAjustesView.swift, Yala/Resources/de.lproj/BandejaUnir.strings, Yala/Resources/en-GB.lproj/BandejaUnir.strings, Yala/Resources/en.lproj/BandejaUnir.strings, Yala/Resources/es-419.lproj/BandejaUnir.strings, Yala/Resources/es-AR.lproj/BandejaUnir.strings, Yala/Resources/es-ES.lproj/BandejaUnir.strings, Yala/Resources/es.lproj/BandejaUnir.strings, Yala/Resources/fr.lproj/BandejaUnir.strings, Yala/Resources/it.lproj/BandejaUnir.strings, Yala/Resources/ja.lproj/BandejaUnir.strings, Yala/Resources/nl.lproj/BandejaUnir.strings, Yala/Resources/pl.lproj/BandejaUnir.strings, Yala/Resources/pt-BR.lproj/BandejaUnir.strings, Yala/Resources/pt-PT.lproj/BandejaUnir.strings, Yala/Resources/pt.lproj/BandejaUnir.strings, Yala/Resources/zh-Hans.lproj/BandejaUnir.strings, YalaTests/CruceCorreoGastoGrupo/, tickets/done/cruce-correo-gasto-grupo-y-ciclo.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día («Quiero encolar las tres»).

## Contexto

Jürgen probó la build 7 de 2.4 el 22-dic y mandó dos capturas:

1. **«La bandeja de correo no reconoció el pago planificado de grupo (era 89 entre 2)».** Llegó el correo de Movistar por S/ 89.90 y en la Bandeja había un borrador de gasto de grupo planificado «Internet» por S/ 44.50 (su mitad de S/ 89.00). No se cruzaron.
2. **«Acá hay un descuadre».** En «Conciliar con tu banco», la fila «Ciclo» parte «11 de nov. – 10 de dic.» en dos líneas y queda descuadrada contra «BCP Crédito» y contra el borde de la tarjeta.

Diagnóstico ya revisado en `origin/2.4`:

- En `Yala/App/Services/InboxPlannedJoin.swift`, `InboxPlannedTargets.build()` descarta los pagos de grupo (`.filter { !$0.isGroupPayment }`, línea 74): los gastos de grupo planificados quedaron fuera del cruce a propósito cuando se diseñó.
- `holdsPlannedOccurrence(_:)` (línea 118) solo acepta `sourceType` `.scheduledPayment` o `.subscription`; el borrador de un gasto de grupo planificado es `.groupScheduledExpense`.
- El borrador del grupo muestra la cuota personal (`draft.amount`, S/ 44.50), no el total del grupo. El total está en `payment.splitTotalAmount` (o `abs(payment.amount)` si falta), como usa `GroupScheduledExpenseTemplateLogic.buildTemplate`. Contra el total (S/ 89.00), los S/ 89.90 difieren S/ 0.90 (~1 %) y sí calzan.
- «Movistar» e «Internet» no comparten palabras, así que la primera vez tiene que preguntar.
- En `Yala/App/Views/Accounts/Conciliador/ConciliadorAjustesView.swift` (`cuentaYMes`), la fila «Cuenta» usa `.padding(DS.Spacing.md)`, pero la fila «Ciclo» usa un `Picker(...).pickerStyle(.menu)` con `.padding(.horizontal, DS.Spacing.md)` y `.padding(.vertical, DS.Spacing.xs)`, y el Picker deja que el texto se parta en dos líneas.

## Qué se pide

### 1. Cruce de correo o Apple Pay con gastos de grupo planificados en la Bandeja

1. En `InboxPlannedJoin.swift`: incluir los `ScheduledPayment` con `isGroupPayment == true` en `InboxPlannedTargets.build()` y aceptar `.groupScheduledExpense` en `holdsPlannedOccurrence(_:)`, sin cambiar el comportamiento de los pagos planificados personales.
2. Cuando `payment.isGroupPayment`, comparar el monto del correo o Apple Pay entrante contra el **total del grupo** (`-abs(payment.splitTotalAmount ?? abs(payment.amount))`), no contra la cuota personal (`draft.amount`), con la misma tolerancia que ya usan los planificados personales. Que también entre a la IA liviana (`Yala/App/Services/BandejaIAServicio.swift`, y `Yala/App/Logic/BandejaPlanificadoMatchLogic.swift` si ahí vive la comparación) para poder sugerir parejas como Movistar (S/ 89.90) ↔ Internet (S/ 89.00 total, S/ 44.50 cuota).
3. Coincidencia dudosa (primera vez con nombre distinto, o diferencia de monto dentro de lo dudoso): preguntar en la Bandeja **«¿Es tu gasto de grupo «Internet»?»**, mostrando el total real del correo y la nueva cuota recalculada. Reusa la tarjeta de pregunta de planificados (`Yala/App/Views/Inbox/BandejaUnir/InboxPlannedQuestionCard.swift`) con textos propios para grupo si hace falta. Al confirmar, aprender el alias (el comercio del correo) para los meses siguientes, igual que con los planificados personales; al decir que no, no volver a preguntar por esa pareja.
4. Al unir: absorber el correo en el borrador `.groupScheduledExpense`, manteniendo «Separar» en `joinRecordRaw` como en los planificados personales, y guardar el total real para que, al abrir `GroupExpenseFormView` (`GroupScheduledExpenseTemplateLogic.buildTemplate`), ya venga prellenado con el monto real del correo, y la fila de la Bandeja muestre tu nueva cuota y las etiquetas combinadas de las fuentes. Si el reparto es `exact`, mostrar un aviso en el formulario cuando el total difiere, para ajustar los céntimos.
5. Textos nuevos en todos los idiomas (`BandejaUnir.strings` y `BandejaUnirTexto.swift`), en español neutro latinoamericano para es-419.
6. Pruebas unitarias en la subcarpeta nueva `YalaTests/CruceCorreoGastoGrupo/`: el caso Movistar S/ 89.90 contra Internet S/ 89.00 (cuota S/ 44.50), que pregunta la primera vez, que al confirmar aprende el alias y el mes siguiente une solo, que al decir que no no vuelve a preguntar, el reparto exacto con aviso, y que los planificados personales siguen igual.

### 2. Descuadre de la fila «Ciclo» en «Conciliar con tu banco»

En `ConciliadorAjustesView.swift` (`cuentaYMes`): reemplazar el `Picker(.menu)` de «Ciclo» por un `Menu` con label explícito en una sola línea (`.lineLimit(1)` + `.minimumScaleFactor(0.85)` + `chevron.up.chevron.down`) y el mismo `.padding(DS.Spacing.md)` que la fila «Cuenta», para que «11 de nov. – 10 de dic.» no se parta en dos líneas ni se descuadre contra «BCP Crédito» ni contra el borde de la tarjeta. Conserva el identificador de accesibilidad `conciliador_month_picker` y que se sigan pudiendo elegir los mismos períodos. Capturas antes y después, también con texto grande.

Al terminar, deja la nota en `tickets/done/cruce-correo-gasto-grupo-y-ciclo.md`.

## Qué NO hay que tocar

- La lectura de PDF de la conciliación ni el modelo que la lee.
- El diseño del estado vacío de la Bandeja (va en otra sesión de maquetas).
- El cálculo de repartos de grupo más allá de prellenar el total real y avisar en el reparto exacto.
- `gateway/`, `webapp/` y `Web/`.

## Cómo se sabe que está bien

Con el caso de Jürgen, el correo de Movistar por S/ 89.90 pregunta «¿Es tu gasto de grupo «Internet»?» mostrando S/ 89.90 y la nueva cuota S/ 44.95; al confirmar, el borrador del grupo queda unido con el total real y el mes siguiente se une solo. Los planificados personales siguen cruzándose igual. La fila «Ciclo» muestra «11 de nov. – 10 de dic.» en una línea y alineada con «BCP Crédito». Pruebas nuevas en verde y PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN») por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Si un PR abierto toca los mismos archivos, parte de `origin/2.4`, trabaja y rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR; resuelve tú los choques. No esperes el CI ni el merge de ningún PR ajeno.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

Decisiones tomadas antes de escribir código (22-dic-2026, sin consultar: son técnicas o las fija el encargo).

- **D1 · Contra qué se compara.** En un pago de grupo, el cargo se compara con el total del grupo y con la moneda del pago, no con la cuota ni con la moneda de la cuenta del borrador.
- **D2 · Dónde vive el total real.** En `joinRecordRaw`, que ya guarda el cargo absorbido; no hay campo nuevo en el modelo ni migración. El borrador guarda la cuota nueva.
- **D3 · Cuota nueva.** Proporcional: total real × cuota / total, al céntimo (89.90 → 44.95). En reparto exacto la cuota se conserva, y el formulario avisa de que el total cambió.
- **D4 · «El mes siguiente se une solo».** Un pago personal fijo con otro monto pregunta siempre. En los de grupo, un monto igual (±0,01) a uno ya confirmado para ese pago cuenta como fuerte; un monto nuevo vuelve a preguntar. Los personales no cambian.
- **D5 · Lo aprendido sobrevive a la aprobación.** Al aprobar un gasto de grupo su borrador se borra, y con él el alias. Si el borrador absorbió un cargo, se conserva una marca aprobada que no sale en Archivados ni cuenta el pago dos veces.
- **D6 · Otra moneda.** Si el cargo llega en una moneda distinta a la del pago, se une solo tras preguntar y conserva total y cuota planificados.
- **D7 · Textos propios de grupo** para título y detalle; los botones de la tarjeta se reutilizan.
