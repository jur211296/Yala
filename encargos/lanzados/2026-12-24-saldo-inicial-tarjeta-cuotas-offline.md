Yala
# Saldo inicial de tarjeta en cuotas: dos teléfonos sin conexión dejan mal la deuda
---
card: YAL-741
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
depende: Yala/cierre-2-4-y-testflight
toca: Yala/App/Logic/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasLogic.swift, Yala/App/Logic/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasService.swift, Yala/App/Views/Planning/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasView.swift, YalaTests/SaldoInicialTarjetaCuotasOffline/, tickets/done/saldo-inicial-tarjeta-cuotas-offline.md
---

Escrito: 2026-12-23. Jürgen aprobó los hallazgos de cierres ese día en su 1:1 (t2562u). Esta sesión va **después del cierre de 2.4 y la subida a TestFlight**: la cola la hace esperar a esa sesión, porque obliga a convertir saldos ya guardados.

## Contexto

Hallazgo `h-0311306c60` del cierre del segundo lote de dinero (PR #1685): con 4.000 de saldo inicial, si un teléfono sin conexión pasa 1.000 a cuotas y otro 500, la deuda queda en 5.000 o 4.500 al sincronizar. Propuesta del hallazgo: guardar siempre todo lo que se debía y calcular lo que queda restando las partes pasadas a cuotas.

## Qué hay que hacer

1. Reproduce el caso con una prueba que simule los dos teléfonos sin conexión y la sincronización posterior.
2. Guarda siempre la deuda total del saldo inicial y calcula lo que queda restando las partes pasadas a cuotas, de modo que el orden de sincronización no cambie el resultado.
3. Migra con cuidado los saldos ya guardados: sin perder ni duplicar deuda, y sin cambiar el esquema de iCloud de producción. Si la migración exigiera un campo nuevo en iCloud, no lo despliegues: usa lo que ya existe o deja `BLOQUEANTE:` con lo que haría falta.
4. Pruebas nuevas en `YalaTests/SaldoInicialTarjetaCuotasOffline/`: el caso de dos teléfonos, un solo teléfono, y saldos guardados con el formato anterior. Nota del trabajo en `tickets/done/saldo-inicial-tarjeta-cuotas-offline.md`.

## Qué NO hay que tocar

- Los datos reales de Jürgen y el esquema de iCloud de producción.
- El resto de las cuotas y las ventas en cuotas, salvo lo mínimo para leer el saldo restante; si hace falta, dilo.

## Cómo se sabe que está bien

Con 4.000 de saldo inicial, si un teléfono sin conexión pasa 1.000 a cuotas y otro 500, la deuda queda en 2.500 al sincronizar; los saldos ya guardados se convierten sin perder ni duplicar deuda; pruebas nuevas en verde y PR en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en semi, sin decisión vital: las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Qué significa «la deuda queda en 2.500»?** → Lo que queda al contado: 4.000 menos 1.000 y 500 en cuotas. Lo que
se debe en total sigue siendo 4.000. Por qué: pasar a cuotas no perdona deuda. Descartado: que el total baje a 2.500.

**D2 · ¿Cómo se guarda para que el orden no importe?** → El importe del saldo inicial sigue siendo «lo que queda», y a su
lado viaja qué partes tiene ya descontadas y por cuánto. Todo lo que se debía es siempre lo que queda más esas partes, y
al sincronizar se descuenta la que falte. Por qué: el importe lo suman la app, la web, los widgets y las versiones
anteriores; si guardara el total, todos contarían dos veces lo pasado a cuotas. Descartado: guardar el total como número
aparte (borrar, mover o editar una parte desde Registros lo dejaría viejo y la deuda cambiaría sola) y un contraapunte
por cada parte (un registro extra a la vista y un «pago» falso en el corte).

**D3 · ¿En qué campo?** → `metaRef`, que ya existe en iCloud de producción y en la nube, y que las cuotas con intereses
ya usan igual. Sin esquema nuevo. Descartado: `splitTotalAmount` (se ve en el detalle y se exporta).

**D4 · ¿Cuándo se convierten los saldos ya guardados?** → En su primer cambio de cuotas, no al actualizar. Lo que ya
cuadra no se toca. Por qué: convertir en bloque un teléfono a medio descargar fijaría una deuda equivocada.

**D5 · ¿Cuándo se completa lo que falte?** → Cuando llegan cambios de otro dispositivo, al arrancar o volver a la app y al
abrir el formulario. Pide tocar `AppBootstrapper.swift`, fuera del `toca:` (nadie más lo tiene): sin eso no correría.
