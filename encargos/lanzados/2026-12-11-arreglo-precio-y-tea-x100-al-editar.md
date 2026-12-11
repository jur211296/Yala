Yala
# Arreglar precio y TEA ×100 al editar ventas y compras en cuotas (build 2 de 2.4)
---
toca: docs/RUNBOOK-staging-ddl.md, Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasEditorView.swift, Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift, Yala/App/Views/Planning/Cuotas24/PrestamoBancoEditorView.swift, Yala/App/Logic/VentasEnCuotas24/VentaCuotasLogic.swift, Yala/App/Logic/Cuotas24/CompraEnCuotasLogic.swift, Yala/App/Logic/Helpers/MontoEditableLocal.swift, YalaTests/ArregloX100AlEditar/, tickets/backlog/2026-12-11-precio-y-tea-x100-al-editar-cuotas.md, tickets/done/2026-12-11-precio-y-tea-x100-al-editar-cuotas.md
esfuerzo: medium
cierre: cierra-sola
pruebas-pesadas: no
---

Pedido de Jürgen (11-dic, decisión t2359s12967-resp): la build 1 de 2.4 sube igual y estos dos fallos se arreglan en la build 2. Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar».

## El problema (lo encontró el barrido QA 2.4 parte B, PR #1438)
Con el teléfono en una región que usa punto para los miles (es-ES, pt-BR, es-AR, es-CO, es-CL…):
1. Al **editar** una venta en cuotas, el precio se guarda multiplicado por 100. Card: «Al editar una venta en cuotas, el precio se multiplica por 100 si el teléfono usa punto como separador de miles».
2. Al **editar** una compra en cuotas con intereses, la TEA se guarda multiplicada por 100. Card: «Al editar una compra en cuotas con intereses, la TEA se multiplica por 100 si el teléfono usa punto como separador de miles».
Lee primero el informe de la parte B en `docs/qa/barrido-2-4-build-1/parte-b/` (rama del PR #1438 si aún no entró) con los pasos exactos.

## Qué se pide
1. Encuentra la causa raíz: lo más probable es que el valor guardado se vuelva a texto con un formato y se lea con otro locale al editar. Arréglalo en un solo sitio reutilizable (por ejemplo `Yala/App/Logic/Helpers/MontoEditableLocal.swift`) y úsalo en los dos editores. Revisa si el editor de préstamo de banco tiene el mismo patrón y, si lo tiene, arréglalo también; si no, no lo toques.
2. Tests en `YalaTests/ArregloX100AlEditar/`: ida y vuelta (guardar, abrir para editar, guardar sin cambios) para precio y TEA en es-PE, en-US, es-ES, pt-BR y de-DE; el valor no debe cambiar.
3. Pruebas: compila una vez y corre solo los tests filtrados sin recompilar (`qa/scripts/pruebas-rapidas.sh` si ya existe; si no, `build-for-testing` + `test-without-building -only-testing`). Comprueba el caso en el simulador con región es-ES. Permiso para un segundo simulador o el iPhone 14 por DeviceMCP solo si hace falta, con las reglas de siempre: en el iPhone 14 (cuenta real de Jürgen) no modificar datos existentes, datos de prueba solo como `PRUEBA-…` borrados antes de cerrar y listados, nada en Compartido ni grupos, nunca cerrar sesión, restaurar, desinstalar, reinstalar ni actualizar TestFlight. Nunca el teléfono personal de Jürgen. Yala Dev solo con `test@yala-app.pe`.
4. Ticket por archivo (backlog → done) y enlaza las dos cards con `tablero`; muévelas según el cierre.
5. PR contra `2.4` en auto-merge, sin firma de IA en commits ni PR; rebasa una vez antes de abrirlo y cierra sin esperar el CI ni el merge de otro PR.
6. **Runbook (anotación, sin desplegar nada):** Dan ya aplicó el 11-dic en staging y producción, desde origin/2.4 (c7e1b5d316), las migraciones g43_01, prestamos_2_4, g44_01, cuotas_2_4, metas_2_4 y ventas_cuotas_2_4. Todas devolvieron `[]` y la g42_01 ya estaba. En `docs/RUNBOOK-staging-ddl.md`, marca esas seis como aplicadas en staging y producción, con la fecha y «aplicado por Dan». Agrega también: Worker en producción e26ef88f (manifest 18, grupos 5), e iCloud con el import a Development y el Deploy a Production (12:45 Lima, solo altas) hechos en yala y yala.dev. Edítalo al final, después de rebasear.
7. Entrega: artifact visual de Claude con la causa, antes y después, y la tabla de tests por región.

## Qué NO hay que tocar
- Solo lo de `toca:`. Nada de TestFlight ni de versión o build. Sin despliegues.

## Reglas de siempre
- La máquina la asigna el coordinador. Unas 2 h; si pasas de 5 compactaciones, cierra con PR parcial y deja un encargo de continuación. Borra tu DerivedData al cerrar y quita tu worktree tras el merge. Toma el turno de merge con `turno_merge.py`.

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección» (o «Nada»).

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **Causa:** los tres editores rellenan el campo con `String(format: "%.2f", locale: en_US_POSIX)` y lo leen con `AmountInputHelper.parseDecimal`, que usa la región del teléfono. → Arreglo en un solo sitio, `MontoEditableLocal.texto(_:)`: escribe con el decimal de la región, sin miles y con dígitos latinos. No se toca `parseDecimal` (lo usa toda la app).
2. **Préstamo de banco:** tiene el mismo molde en tres campos (monto, TEA, cuota del banco). → Se arregla también, como pide el encargo.
3. **Fuera del toca con el mismo molde (`%.2f` leído con la región):** saldo inicial de la cuenta (`AccountFormViewModel`) y el monto de un borrador al abrir Nuevo registro (`NewTransactionViewModel`). → No se tocan; van a «Encontrado» con card.
4. **Tests:** Swift Testing, ida y vuelta por región (es-PE, en-US, es-ES, pt-BR, de-DE) del helper y cableado (ningún editor de cuotas vuelve al formato POSIX).
5. **Simulador:** comprobación en es-ES con el editor de ventas (conductor temporal o a mano por Device MCP), sin iPhone 14.
