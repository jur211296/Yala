---
id: 2026-12-05-barrido-qa-2-3-1-tras-tirones
status: done
priority: medium
area: "qa"
created: 2026-12-05
updated: 2026-12-06
source: "encargo encargos/lanzados/2026-12-05-barrido-qa-2-3-1-tras-tirones.md · card tablero-barrido-qa-de-2-3-1-despues-de-los-tiron-19mz"
---

# Hallazgos del barrido de QA de 2.3.1 tras los tirones

Barrido hecho el 5-dic-2026 en la Mini sobre `origin/2.3.1` (`45456b4f0`), con Yala Dev contra staging en el simulador
y en el iPhone 14. Sigue en el backlog mientras H1 esté abierto.

## Resultado

- Los arreglos de los tirones no rompieron ningún flujo. En el simulador, con 3.100 registros, las cifras cuadran tras
  alta, edición, borrado, pago y aprobación de la Bandeja. La tanda de flujos críticos pasa 25 de 25.
- En el iPhone 14 pasan la entrada, «Crear mi primer grupo» sin relanzar (card raqp) y el cierre de sesión.
- Cinco cards pasan a done: `0a96`, `qqe3`, `ru43`, `raqp` y `b8ca`.
- **La subida final puede seguir: sí, en cuanto esté desplegado lo de Compartido** (card 8ump). El campo
  `CD_chosenGroupID` falta en iCloud Production y el preflight frena la subida sin él.

Informe: `docs/qa/barrido-2-3-1-tras-tirones/lista.md` · Tanda: `docs/qa/barrido-2-3-1-tras-tirones/tanda.md`.

## Hallazgos

### H1 · «Crear mi primer grupo» puede quedarse girando sin salida

Card: `tablero-crear-mi-primer-grupo-puede-quedarse-gir-139i`. Gravedad media. **No frena la subida final**: es
intermitente, tiene salida (cerrar la app) y no pierde datos.

**En lenguaje de usuario.** Instalo Yala, toco «Dividir gastos con amigos», entro con Google y elijo «Crear mi primer
grupo». La pantalla dice «Estamos subiendo tus últimos cambios a iCloud y dejando este dispositivo listo para tu
grupo…» y no pasa de ahí: más de 7 minutos girando, sin ningún botón. Cierro Yala, la abro y estoy otra vez en la
bienvenida.

**Lo medido.**

- iPhone 14, Yala Dev de `45456b4f0`, instalación nueva, cuenta de prueba de staging. Falló 1 de 3 intentos; los otros
  dos pasaron a «Ya casi está» en 18 s y en 1,1 s (el último con instalación limpia).
- La espera de la copia a iCloud tiene tope de 45 s (`Yala/App/Logic/PrivateSignOutExportGateLogic.swift:162`), así
  que el atasco está en otro paso del cierre de sesión que lanza la puerta
  (`Yala/App/Views/Onboarding/WelcomeGroupsGateView.swift:1012`, `returnToNeutral`). No hay logs del dispositivo de ese
  intento.
- Desde `a6e84f422` (barrido del 4-dic, donde la puerta pasó), `CloudSessionSignOut.swift` y
  `CloudSignOutFlowLogic.swift` solo cambiaron en una cifra de progreso y un `nonisolated`. La puerta no cambió. No lo
  trajeron los tirones.
- No se pudo medir contra la 2.3 de la App Store ni contra la build 1 de 2.3.1. En el iPhone 14 esas builds tienen la
  cuenta real de Jürgen, y llegar a la puerta exige cerrar su sesión.
- Captura: `docs/qa/barrido-2-3-1-tras-tirones/capturas/i02-primer-grupo-atascado-5min.jpg`.

**Criterios de aceptación.**

- [ ] La pantalla de progreso de la puerta de Grupos nunca gira sin salida: termina en «Ya casi está», en el aviso de
  espera agotada o en un error con botón.
- [ ] Un test fija ese techo.
- [ ] Si se reproduce con logs, la causa queda escrita en este ticket.

## Cierre de H1 (6-dic-2026, lote «fallas visibles de 2.3.1»)

- **No se reprodujo con logs**: el atasco fue 1 de 3 en el iPhone 14 y no dejó traza. La causa queda **inferida, no
  medida**: en la fase `.working` del cierre que lanza la puerta hay esperas sin techo efectivo. La más clara, el
  desregistro del token de avisos (`PushTokenSignOutSeam.clearForSignOut`): su grupo de tareas espera a TODAS sus tareas
  aunque venza su plazo de 4 s, así que una petición que no vuelve lo cuelga. También un ciclo de red del canal de Grupos
  sin tope propio y el tope de 45 s de la subida, que solo se mira entre intentos.
- **Arreglo** (`CloudSessionSignOut.withNeutralReturnCeiling`, lógica en `GroupsGateNeutralReturnCeiling`): la vuelta al
  neutro de la puerta lleva techo de 180 s antes del arm. Pasado el techo, la fase pasa a `.blocked(.transient)` y la
  puerta enseña su aviso de siempre con «Volver»; la corrida que despierte tarde no vuelve a `.working` ni arma el
  borrado. Ajustes y la hoja del cambio de Apple ID no cambian. Deja rastro en Console.app (`com.yala` / `CloudSignOut`,
  «neutral return abandoned»).
- **Test**: `YalaTests/FallasVisibles231/NeutralReturnCeilingTests` cuelga ese desregistro de verdad y comprueba el aviso,
  que no se arma nada al despertar y que «Volver» deja el coordinador listo.
- **Fuera de este arreglo**, con ticket propio: lo que pasa DESPUÉS del arm (el cambio de almacén en caliente y su
  re-arranque) y el plazo del desregistro que no corta. Ticket
  `tickets/backlog/2026-12-06-fallas-visibles-2-3-1.md`.
