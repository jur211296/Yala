---
card: YAL-120
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-25
pruebas-pesadas: si
toca: Yala/Models/Account.swift, Yala/Models/TransactionItem.swift, Yala/App/ViewModels/NewTransactionViewModel.swift, Yala/Services/DraftService.swift, Yala/Services/TransactionService.swift, YalaTests/InsertarEnCuentaGrande/, tickets/done/insertar-en-cuenta-grande-sin-congelar.md
---
# Guardar un movimiento en una cuenta con 20.000 sin congelar la app un cuarto de segundo

## Contexto

Escrito: 2026-12-25. Jürgen aprobó el 25-dic (t2575u) mover el backlog de producto de 2.4: a la cola directo lo ya decidido. YAL-120 es rendimiento, sin decisión visual.

Ticket `tickets/backlog/2026-12-03-insertar-en-cuenta-grande-reescribe-la-lista-inversa.md`. Medido el 3-dic en el simulador de la Max: asignar la cuenta a un movimiento nuevo (`tx.account = cuenta`) cuesta 0,27 s del hilo principal en una cuenta con 20.000 movimientos tras cada guardado (la primera vez, 2 ms); guardar, 35 ms. La causa es que SwiftData reescribe la lista inversa (`Account.transactions`) al asignar la relación; la misma trampa que `.claude/rules/swiftdata-cloudkit.md` documenta para el pase de referencias colgadas (`DanglerRelationshipBatch`). Quedó fuera del lote C de 2.3.1 porque el arreglo toca cómo se enlaza el movimiento con su cuenta, que alimenta saldos y el canal de la nube.

Siguiente paso anotado: medir si asignar desde el lado de la lista (`account.transactions?.append`) o evitar que la lista inversa esté materializada antes de asignar quita el coste, sin cambiar lo que sube a la nube; con revisión de checklist (dinero y nube).

## Qué se pide

1. Reproduce la medición con una cuenta de 20.000 movimientos en disco y anota el antes.
2. Prueba las salidas anotadas y elige la que quite el coste sin cambiar saldos, relaciones ni lo que viaja a la nube. Si la buena salida está en el modelo (`Account.transactions`, `TransactionItem.account`), comprueba que no cambia el hash del modelo ni pide migración.
3. Aplica la salida a los caminos de alta de un movimiento (alta nueva, aprobar un borrador de la Bandeja) si comparten la causa. No hace falta tocar importaciones masivas, que ya usan `RelacionesEnLote`.
4. Si ninguna salida es segura para dinero o nube, no cambies el código: deja la medición y el motivo.

El `toca:` nombra los archivos probables; confirma en el código. Pruebas nuevas en `YalaTests/InsertarEnCuentaGrande/`. Nota en `tickets/done/insertar-en-cuenta-grande-sin-congelar.md`; mueve allí el ticket de backlog si queda resuelto.

## Qué NO hay que tocar

- Saldos, cálculos de dinero y el contenido que sube a la nube o a CloudKit.
- El esquema de CloudKit y las migraciones, salvo comprobar que no cambian.
- `gateway/`, `webapp/`, `Web/`. No despliegues nada ni subas a TestFlight.

## Cómo se sabe que está bien

- Guardar un movimiento en una cuenta con 20.000 no bloquea el hilo principal más de 50 ms, con una prueba que lo mida; tabla de antes y después.
- El movimiento queda enlazado a su cuenta igual que antes, y los saldos y lo que sube a la nube no cambian (pruebas existentes de saldos y sincronización en verde).
- PR a `2.4` en auto-merge, con la medición en la card YAL-120.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que cada punto sigue vigente; si alguno ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- La sesión arranca ya sobre `origin/2.4`, sin esperar el CI ni el merge de otro PR; justo antes de abrir tu PR, `git fetch` + un solo rebase sobre `origin/2.4`, y build/simulador una vez después. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/`, `gateway/` ni `tickets/` enteros. El catálogo de textos (`Yala/Resources`) no se reserva: textos nuevos en su bloque, en los 16 idiomas.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».
