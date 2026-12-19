Yala
# Evitar que un gasto compartido ya repartido vuelva a aparecer en Bandeja de Entrada
---
escrito: 2026-12-19
cierre: cierra-sola
esfuerzo: medium
card: YAL-619
release: no
toca: Yala/Services/Groups/GroupTransactionBridge.swift, Yala/Services/Groups/GroupBridgeRaceCleaner.swift, Yala/Services/Groups/GroupsPendingBridgeResume.swift, Yala/App/Logic/GroupDraftFinalizationLogic.swift, Yala/Services/DraftService.swift, Yala/App/ViewModels/InboxViewModel.swift, Yala/App/AppBootstrapper.swift, YalaTests/BandejaGastoCompartidoRepartido/, tickets/backlog/2026-12-19-gasto-compartido-repartido-vuelve-bandeja.md, tickets/done/2026-12-19-gasto-compartido-repartido-vuelve-bandeja.md
---

## Contexto
Jürgen lo reportó el 19-dic a las 09:59 (hora de Lima), con dos capturas de las 9:13: «ayer repartí este gasto compartido y hoy ha vuelto a aparecer en bandeja pero ya está repartido».

Caso exacto:
- El gasto compartido «SIP», S/ -510.00, del grupo «Jurpi ❤️», se repartió el 18-dic.
- Ya figura en Registros como «SIP · Sin categoría · Jurpi ❤️», con el badge % de repartido en el grupo.
- El 19-dic ese mismo gasto reapareció en Bandeja de Entrada → Pendientes, bajo «18 de diciembre», como «SIP · Falta: Categoría · Gasto compartido · Ayer · S/ -510.00».

Antecedentes (no rehacer, solo usarlos de guía):
- YAL-442, PR #1481 (14-dic): el mismo gasto «sip» S/ -510 de Jurpi salía DOS veces en Pendientes por copias de dos dispositivos. Arreglo: GroupExpenseTwinDraftLogic + GroupBridgeRaceCleaner.mergeTwinDrafts. Ticket: tickets/done/2026-12-14-bandeja-gasto-compartido-doble.md.
- PR #1442 (11-dic): pagos planificados ya registrados volvían a la Bandeja como pendientes. Arreglo: Yala/App/Logic/BandejaSinReaparecer/PagoYaRegistradoLogic.swift. Ticket: tickets/done/2026-12-11-pagos-registrados-reaparecen-en-bandeja.md.
- Pista en el código, sin darla por cierta: GroupBridgeRaceCleaner.cleanupPendingDraftsWithMatchingTX solo quita borradores de gasto de grupo que piden cuenta (needsUserInput contiene account), no los que piden solo la categoría (subcategory). Y el puente crea un borrador «puntero» de subcategoría cuando la transacción queda sin clasificar (GroupTransactionBridge, shouldCreateVirtualSubcategoryPointer).
- Rama base: 2.4. La card es YAL-619.

## Qué se pide
1. Reproducir el caso con datos ficticios (Yala Dev) y encontrar la causa raíz de que un gasto compartido de grupo ya repartido, que ya figura en Registros, vuelva a Pendientes de la Bandeja. Revisar si el borrador se recrea al sincronizar (Grupos, nube o iCloud), al reabrir la app al día siguiente, o porque otro dispositivo de la cuenta lo crea o lo revive.
2. Arreglarlo de raíz: un gasto compartido ya repartido y ya registrado no vuelve a Pendientes, ni al día siguiente, ni al reabrir, ni tras sincronizar entre dispositivos. Nada de esconder la fila solo en la vista.
3. Limpiar los pendientes fantasma que ya existen de gastos compartidos ya repartidos (entre ellos el de SIP S/ -510.00), de forma idempotente, sin tocar registros reales, ni el gasto del grupo, ni los saldos del grupo, ni borradores que la persona todavía tiene que completar de verdad.
4. Cubrirlo con pruebas unitarias en YalaTests/BandejaGastoCompartidoRepartido/ que fallen antes del arreglo y pasen después (reaparición al sincronizar, al día siguiente o al reabrir, entre dispositivos, y limpieza de fantasmas sin tocar registros). Compilar UNA vez (build-for-testing, simulador por su id, -derivedDataPath propio) y correr las pruebas filtradas sin recompilar; la suite completa, una sola vez antes del PR.
5. Ticket en tickets/backlog/2026-12-19-gasto-compartido-repartido-vuelve-bandeja.md con la causa encontrada, y nota de cierre en tickets/done/2026-12-19-gasto-compartido-repartido-vuelve-bandeja.md (puedes moverlo de backlog a done).

Si la causa vive en un archivo fuera del toca, amplía el toca solo con ese archivo y anótalo en el cierre; si fuera algo grande (más de unos 15 archivos o cambio de esquema), cierra con el diagnóstico, el arreglo mínimo seguro y un encargo de continuación.

## Qué NO hay que tocar
- Datos reales de Jürgen, el iPhone personal de Jürgen, y el esquema de iCloud de Production.
- Saldos y gastos reales del grupo «Jurpi ❤️» y de cualquier grupo real.
- El diseño de la Bandeja.
- Commits y PR sin firma de IA (nada de «Generated with…» ni Co-Authored-By de asistentes).

## Reglas de integración y dispositivos
- Deja el PR en auto-merge sin esperar CI ni otros PRs. Antes de abrir el PR, haz un único rebase sobre origin/2.4.
- Permiso explícito para un segundo simulador o el iPhone 14 de QA (tope: 2 en la Max, 1 en la Mini). Simuladores solo con Debug-Dev; en el iPhone 14 solo Debug-Dev, nunca encima de la Yala de TestFlight.
- Seguridad del iPhone 14 de QA: datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar; nunca modificar datos reales, nunca tocar Shared ni grupos reales, nunca tocar el esquema de iCloud de Production. Si está ocupado, sigue con simulador.
- Pipeline serial: limpiar, compilar con xcodebuild -jobs 2 sin simulador arrancado, arrancar un simulador, correr pruebas, apagarlo.

## Cómo se sabe que está bien
- Un gasto compartido ya repartido no vuelve a Pendientes de la Bandeja, ni al día siguiente, ni al reabrir la app, ni tras sincronizar entre dispositivos.
- El pendiente fantasma de SIP S/ -510.00 desaparece, y el registro real en Registros y el gasto del grupo Jurpi ❤️ quedan intactos.
- Las pruebas nuevas fallan sin el arreglo y pasan con él; las pruebas existentes de Bandeja y Grupos siguen en verde.
- Capturas de antes y después en el simulador en capturas/ del worktree (antes.png, despues.png), listadas en el resumen.
- Al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar, y termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en semi, sin consulta: menores y reversibles)

1. **Qué es «repartido».** El caso de Jürgen es el de la prueba del puente con líneas: Pía paga S/ 510 en «Jurpi ❤️» y
   Jürgen, con «Partir» en la Bandeja, deja su parte como recarga a la tarjeta Sip. Encaja con la fila de Registros
   («Sin categoría», badge %: la pata de «Grupos» en forma de recarga no lleva categoría) y con el puntero que vuelve
   (S/ -510, la parte entera: nace en una pasada en la que la receta no se aplicó). Inferido del código; sus datos no se miran.
2. **Causa raíz.** El puente solo da por contestada la categoría si la receta SE APLICA en esa pasada. Una pasada sin
   aplicarla (cuenta destino que aún no bajó, otro dispositivo sin la receta todavía, sesión no privada al arrancar)
   devuelve la pata a «tu parte sin categoría» y rehace el puntero «Falta: Categoría». Nadie lo quita: el puente solo
   vuelve a pasar si el gasto cambia, `cleanupPendingDraftsWithMatchingTX` solo mira los que piden cuenta y
   `mergeTwinDrafts` solo funde copias.
3. **Arreglo en origen**: una receta guardada (aunque no se aplique) cubre la categoría — `GroupDraftFinalizationLogic.splitLinesCoverSubcategory`.
4. **Limpieza de los ya creados**: `GroupBridgeRaceCleaner` quita el puntero pendiente que pide SOLO la categoría si
   alguna pata del gasto lleva receta. Corre en las mismas dos puertas de `mergeTwinDrafts` (al abrir la Bandeja antes de
   montar filas, y tras cada sincronización con el almacén quieto y la Bandeja fuera de vista), sin fecha de corte y sin
   botón: lo que sale es un borrador que la app creó y que ya está contestado. Nunca toca registros, gasto ni repartos;
   nunca el «Sí, registrar», el que pide cuenta, liquidaciones ni el aviso de «no cuadra».
5. **Editados**: se quitan igual. El puntero solo guarda una categoría elegida a medias, y aprobarlo clasificaría la
   pata en forma de recarga (dato peor). Asumido.
6. **No se toca `AppBootstrapper`** (otra sesión viva lo toca): las dos puertas ya están dentro del limpiador.
7. **Fuera de alcance, a «Encontrado»**: que una pasada con la cuenta destino ausente deshaga las patas de la receta
   (vuelven en la pasada siguiente) es otro comportamiento del puente, documentado como «se recupera sola».
