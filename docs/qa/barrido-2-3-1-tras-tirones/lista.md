# Barrido de QA de 2.3.1 tras los tirones

Hecho el 5-dic-2026, de 22:24 a 23:55, en la Mini. La base es `origin/2.3.1` en `45456b4f0` (merge del PR #1347, el
último de la serie de tirones). Yala Dev contra staging en el simulador (iPhone 17 Pro) y en el iPhone 14. El TestFlight
del iPhone 14 no se abrió.

Resumen visual: https://claude.ai/artifact/C7YMc9CuM9fNA2ingnx68d

**La subida final puede seguir: sí, en cuanto esté desplegado lo de Compartido.** Los arreglos de los tirones no rompieron
ningún flujo: el recorrido en el simulador cuadró en todas las pantallas, la tanda de flujos críticos pasó 25 de 25, y en
el iPhone 14 pasaron la entrada, «Crear mi primer grupo» y el cierre de sesión. Pero el despliegue de la card 8ump sigue
sin hacer:

- falta el campo `CD_chosenGroupID` en iCloud Production, y sin él `scripts/asc-preflight.sh` frena la subida;
- falta la columna `g40_01` en staging y en producción;
- los dos gateways siguen con el Worker v12, y el cliente espera el 13.

El hallazgo nuevo (H1) no frena la subida: es intermitente, tiene salida y no pierde datos.

## Qué se probó

### Simulador: los arreglos de los tirones (3.100 registros sembrados)

Yala Dev con `-uitest -uitest-seed-volumen`. Cada paso comprueba que las cifras cuadran entre pantallas.

| # | Paso | Resultado | Captura |
|---|---|---|---|
| 1 | Presupuestos antes de tocar nada | Cifras de partida | `capturas/sim-01-presupuestos-antes.jpg` |
| 2 | Registrar un gasto y volver al Panel | El saldo y «Últimos registros» se ponen al día | `sim-02-panel-tras-gasto.jpg` |
| 3 | Presupuestos (página que estaba oculta) | Se pone al día al volver, con el gasto nuevo | `sim-03-presupuestos-despues.jpg` |
| 4 | Registros con «Todo el tiempo» y filtros | Lista y totales por mes correctos | `sim-04-registros-todo-el-tiempo.jpg` |
| 5 | Editar el importe del gasto | Registros muestra el importe nuevo | `sim-05-registros-tras-editar.jpg` |
| 6 | Presupuestos tras la edición | Cuenta el importe nuevo | `sim-06-presupuestos-tras-editar.jpg` |
| 7 | Borrar el gasto | Presupuestos vuelve a la cifra de partida | `sim-07-presupuestos-tras-borrar.jpg` |
| 8 | Marcar un pago planificado como pagado | Pagos, el Panel y Registros lo reflejan | `sim-08-pagos-tras-pagar.jpg` |
| 9 | Aprobar un borrador de la Bandeja | Sale de la Bandeja y entra en Registros | `sim-09-bandeja-tras-aprobar.jpg` |
| 10 | Panel tras la Bandeja | Saldo al día | `sim-10-panel-tras-bandeja.jpg` |
| 11 | Flujo de caja | Abre y cuadra con el mes | `sim-11-flujo-de-caja.jpg` |
| 12 | Compartido: saldos de un grupo | Correctos | `sim-12-grupo-saldos.jpg` |
| 13 | Mandar Yala al fondo y volver | La pantalla vuelve al día, sin recargar de más | `sim-13-vuelta-del-fondo.jpg` |
| 14 | Presupuestos al final | Cuadra con todo lo anterior | `sim-14-presupuestos-final.jpg` |

### Simulador: tanda de flujos críticos

XCUITest de las áreas que tocaron los tirones (Panel, Registros, Bandeja, Presupuestos, Pagos, Compartido y la navegación
entre pestañas), en Debug-Dev: **25 de 25 en verde**, 840 s más 106 s. Los dos casos de `WidgetEntryBackground` fallaron
en la primera corrida porque se compilaron por error en Debug (la app de producción). En Debug-Dev pasaron.

### iPhone 14: Yala Dev contra staging, cuenta de prueba

| Prueba | Resultado | Evidencia |
|---|---|---|
| Entrar con Google (cuenta de prueba) | Pasa | — |
| «Crear mi primer grupo» con la cuenta completa (card raqp) | Pasa: tras «Empezar» se abre «Nuevo grupo» sin reabrir, y al relanzar va al Panel sin el formulario | `capturas/i03-raqp-nuevo-grupo-sin-reabrir.jpg` |
| «Solo gastos» desde «Cómo usas Yala» | El Panel pasa a «Gastos de diciembre» | — |
| Cerrar sesión desde Ajustes | Pasa: vuelve a la bienvenida en 6,6 s | — |
| La misma puerta de Grupos, primer intento | **Falla 1 de 3 veces**: H1 | `capturas/i02-primer-grupo-atascado-5min.jpg` |

Registrar, editar, borrar, presupuestos, pagos y Panel no se repitieron en el iPhone: el simulador los cubrió con las
cifras comprobadas y los tirones no tocan nada propio del teléfono.

### Despliegue, medido en solo lectura

| Pieza | Estado el 5-dic, 22:23 |
|---|---|
| iCloud Production, `CD_InboxDraft.CD_chosenGroupID` | No está (cktool) |
| Supabase `g40_01` | No está en staging ni en producción |
| Gateway | Staging y producción en manifiesto v12; el cliente espera v13 |

Lo lleva la card 8ump, con los pasos en su «siguiente paso». No es un hallazgo de este barrido.

## Hallazgos

### H1 · «Crear mi primer grupo» puede quedarse girando sin salida

Card `tablero-crear-mi-primer-grupo-puede-quedarse-gir-139i`. Gravedad media. **No frena la subida final.**

En una instalación nueva de Yala Dev: «Dividir gastos con amigos» › «Entrar con Google» › «Crear mi primer grupo». La
pantalla «Estamos subiendo tus últimos cambios a iCloud y dejando este dispositivo listo para tu grupo…» giró más de
7 minutos sin pasar a «Ya casi está» ni al aviso de espera agotada, y sin botón para salir. Al cerrar la app, Yala
vuelve a la bienvenida y hay que empezar de nuevo. Los otros dos intentos pasaron en 18 s y en 1,1 s; el último fue con
instalación limpia.

- La espera de la copia a iCloud tiene un tope de 45 s (`PrivateSignOutExportGateLogic.budgetSeconds`,
  `Yala/App/Logic/PrivateSignOutExportGateLogic.swift:162`). El atasco está en otro paso del cierre de sesión que lanza
  la puerta (`WelcomeGroupsGateView.returnToNeutral`, `Yala/App/Views/Onboarding/WelcomeGroupsGateView.swift:1012`).
- Desde `a6e84f422` (barrido del 4-dic, donde la puerta pasó) los cambios en `CloudSessionSignOut.swift` y
  `CloudSignOutFlowLogic.swift` son triviales: no lo trajeron los tirones.
- No se pudo medir contra la 2.3 de la App Store ni contra la build 1 de 2.3.1. En el iPhone 14 esas builds tienen la
  cuenta real de Jürgen, y llegar a esta puerta exige cerrar su sesión, que está prohibido. Además, el fallo es
  intermitente.
