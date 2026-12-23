---
id: 2026-12-22-destrabe-diario
status: done
priority: medium
area: "ci, tests"
created: 2026-12-22
updated: 2026-12-22
card: YAL-718
source: encargo destrabe-diario-2026-12-22 (rutina del destrabe diario de noche)
---

# Destrabe diario del 22-dic: 19 PR de 2.4 en rojo por falta de runners macOS

## Qué cambia para quien usa la app

Nada por sí solo. Deja entrar en 2.4 el trabajo de la build 7 que esperaba al CI: mascota, widgets, abanico del «+»,
conciliación por PDF y arreglos chicos.

## Lo que se encontró

- De los 19 rojos, 18 eran falsos en su última corrida: GitHub no dio runner macOS y canceló los jobs. El 1674 cerró a
  las 21:42 con un rojo real, después del diagnóstico.
- **El rojo real** nació en el PR 1654 y viaja en el 1661 y el 1674: 11 pruebas de `MascotaGruposFraseTests` comparan
  textos en español, y el simulador del CI está en inglés. En el 1654 no se veía porque esa tanda nunca llegó a correr.
- **Hay PR apilados:** el 1674 contiene enteros el 1654 y el 1661; el 1665 contiene el 1660, el 1662 y el 1663. Cuando
  entra el grande, GitHub da por mergeados los contenidos.

## Por PR

| PR | Qué es | Rojo y qué se hizo | Estado a las 23:10 (Lima) |
|---|---|---|---|
| [#1655](https://github.com/jur211296/Yala/pull/1655) | La mascota en Salud financiera, Grupos y Estadísticas | Rojo falso. Se relanzó la tanda sin runner, pasó y entró. | En 2.4 |
| [#1657](https://github.com/jur211296/Yala/pull/1657) | Prueba de widgets retirados | Rojo falso. Se relanzó la tanda sin runner, pasó y entró. | En 2.4 |
| [#1666](https://github.com/jur211296/Yala/pull/1666) | Compartido respeta el ojo y otros arreglos chicos | Rojo falso. Se relanzó la tanda sin runner, pasó y entró. | En 2.4 |
| [#1674](https://github.com/jur211296/Yala/pull/1674) | El abanico del «+»: cada nombre sale de su botón | Rojo real: 11 pruebas comparaban español con el CI en inglés. Prueba corregida, rama al día, corrida nueva. | CI en marcha, auto-merge activo |
| [#1658](https://github.com/jur211296/Yala/pull/1658) | Presupuesto sin tarjeta en vivo, y medir widgets | Rojo falso, y chocó al entrar otro PR. Conflicto resuelto, compilado y probado; corrida nueva. | CI en marcha, auto-merge activo |
| [#1665](https://github.com/jur211296/Yala/pull/1665) | Widgets de Presupuestos y Pagos, y la galería en ocho | Rojo falso. Rama al día y corrida nueva; el build ya pasó. Contiene otros tres PR. | CI en marcha, auto-merge activo |
| [#1652](https://github.com/jur211296/Yala/pull/1652) | Pruebas que fallaban a ratos: Pro, pagos y «Cómo usas Yala» | Rojo falso. Relanzado dos veces: GitHub volvió a cancelar la primera a los 15 minutos. | CI en marcha, auto-merge activo |
| [#1656](https://github.com/jur211296/Yala/pull/1656) | Auditoría de widgets: de 15 a 8 | Rojo falso. Relanzadas las tres tandas sin runner. | CI en marcha, auto-merge activo |
| [#1659](https://github.com/jur211296/Yala/pull/1659) | Widgets: el ojo y la curva de Saldo | Rojo falso, sin build. Rama al día y corrida nueva. | CI en marcha, auto-merge activo |
| [#1664](https://github.com/jur211296/Yala/pull/1664) | Un monto imposible ya no cierra la app | Rojo falso, sin build. Rama al día y corrida nueva. | CI en marcha, auto-merge activo |
| [#1667](https://github.com/jur211296/Yala/pull/1667) | El freno de archivos con claves | Rojo falso, sin build. Rama al día y corrida nueva. | CI en marcha, auto-merge activo |
| [#1669](https://github.com/jur211296/Yala/pull/1669) | Las siete pruebas apartadas vuelven a contar | Rojo falso. Relanzada la tanda sin runner. | CI en marcha, auto-merge activo |
| [#1671](https://github.com/jur211296/Yala/pull/1671) | El correo del banco se cruza con gastos de grupo | Rojo falso. Relanzadas las tres tandas sin runner. | CI en marcha, auto-merge activo |
| [#1673](https://github.com/jur211296/Yala/pull/1673) | Leer bien los PDF de conciliación | Rojo falso. Relanzadas las dos tandas sin runner. | CI en marcha, auto-merge activo |
| [#1676](https://github.com/jur211296/Yala/pull/1676) | Una sola tarjeta por pago con el iPhone bloqueado | No estaba en la lista. Se canceló durante la sesión y se relanzó solo; el build ya pasó. | CI en marcha, auto-merge activo |
| [#1654](https://github.com/jur211296/Yala/pull/1654) | La mascota flota separada del «+» | Aquí nació la prueba rota; no se veía porque esa tanda nunca corrió. Entra con el 1674, que lleva el arreglo. | Sin relanzar: entra con el que lo contiene |
| [#1661](https://github.com/jur211296/Yala/pull/1661) | El abanico dice el nombre de cada opción | El 1674 lo contiene entero. Sigue sin auto-merge y no se cerró. | Sin relanzar: entra con el que lo contiene |
| [#1660](https://github.com/jur211296/Yala/pull/1660) | Widget «Registrar» | Rojo falso. Entra con el 1665. | Sin relanzar: entra con el que lo contiene |
| [#1662](https://github.com/jur211296/Yala/pull/1662) | Widget «En qué gastas» | Rojo falso. Entra con el 1665. | Sin relanzar: entra con el que lo contiene |
| [#1663](https://github.com/jur211296/Yala/pull/1663) | Gastos suma lo que entró y el neto | Rojo falso. Entra con el 1665. | Sin relanzar: entra con el que lo contiene |
| [#1653](https://github.com/jur211296/Yala/pull/1653) | Ayuda de widgets, Presupuestos y logos de asistentes | Tiene un conflicto y su propia sesión de arreglo en cola. | No se tocó |

## Evidencia

- `MascotaGruposFraseTests` + `AppLanguageSyncTests`: 24 pruebas verdes con el simulador en español y otra vez con
  `-testLanguage en -testRegion US`, que es la condición del CI. Antes, en el CI: 11 pruebas rojas.
- PR 1658, tras resolver `BudgetAlertService.swift`: compila `Yala Dev` y pasan 26 pruebas de 5 suites (`BudgetAlertServiceTests`,
  `AvisoPresupuestoAproximadoTests`, `WidgetsPuestosNombresTests`, `WidgetsPuestosEnvioTests`, `PresupuestoSinTarjetaTests`).
- Sin pruebas de interfaz: ninguno de los dos cambios toca una pantalla.
- Medido con la API el 22-dic (UTC): de los jobs `xcode-27` con runner, 39 de 99 esperaron más de 15 min y corrieron
  (hasta 415 min); de los 79 cancelados sin runner, 42 cayeron a los 15 min justos.

## Para el próximo destrabe

- **Dosificar los relanzamientos no evita las cancelaciones.** Los 15 min parecen contar desde que GitHub intenta
  asignar máquina, no desde que el job entra en cola (inferido de esas esperas). Se relanza todo junto, en orden.
- **Antes de relanzar, mira qué PR contiene a cuál** (`git merge-base --is-ancestor`): relanzar solo el grande ahorra
  de 1 a 4 jobs macOS por cada contenido.
- **Un check cancelado no dice que la prueba pase:** si una tanda nunca corrió, puede esconder un rojo real.
- **El relanzado automático solo actúa una vez** (`relanzar-no-adquiridos.yml`, intento 1). Card YAL-720 y ticket
  `ci-relanzado-automatico-mas-de-un-intento`.
- Si el 1674 volviera a caer, el arreglo de la prueba para el 1654 es el commit `cd116aaf2`, hijo directo de su punta.
- Si el 1665 o el 1674 caen por un rojo real, toca relanzar sus contenidos por separado.
