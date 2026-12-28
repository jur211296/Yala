---
id: 2026-12-27-ciclo-dia-de-pago-base-y-menu
status: done
priority: medium
area: "panel, statistics, periods"
created: 2026-12-27
updated: 2026-12-27
card: YAL-788
source: "YAL-27, propuesta A; Jürgen la eligió el 27-dic (t2581u-4)"
---

# «Mi mes»: el mes que empieza el día que te pagan

Una opción más en el menú de período del Panel, Estadísticas y Registros. Con cobro el 25, va del 25 nov al 24 dic.

## Qué cambia

- **La primera vez** que se toca «Mi mes», Yala pregunta «¿Qué día te pagan?». Después se cambia en el mismo menú, en
  «Día en que te pagan: 25».
- **Nunca va a secas:** sin día dice «Empieza el día que te pagan»; con día, lleva sus fechas en el menú, bajo la píldora y
  en Estadísticas.
- **«Mi mes» se despliega** en el ciclo actual y «Mi mes pasado». iOS no deja que un menú pase de unos 518 pt: con dos filas
  sueltas, «Personalizado» quedaba fuera en cualquier iPhone.
- Las flechas de Estadísticas van de ciclo en ciclo, y la comparación usa el ciclo anterior cortado en el mismo día.
- Días 29 a 31: en los meses cortos empieza el último día.
- Se puede poner como «Período predeterminado». Una versión anterior lee «Este mes» o «Mes pasado».
- «Este mes» y los demás períodos no cambian. Las tarjetas conservan su día de corte y su día de pago.

## Dónde está

`Yala/App/Logic/CicloDeCobro/` y los casos `payCycle` y `lastPayCycle` de `DetailPeriod`. El ciclo en curso cuenta hasta hoy,
como «Este mes»; las fechas que se enseñan son las del ciclo entero (`wholePayCycle`).

## Queda para la segunda pieza

- **Presupuestos:** sus meses siguen siendo de calendario.
- **Avisos de Estadísticas:** «el período cierra el 31 dic» habla del presupuesto, no de «Mi mes».
- **Informes:** su menú no ofrece «Mi mes». Si el Panel lo tenía puesto, su píldora dice las fechas.
- **Los dos primeros días del ciclo:** «Este mes» esconde los porcentajes los días 1 y 2 (`PanelEarlyMonthLogic`); «Mi mes»
  todavía no.
- **Widgets, Siri y Yala IA:** no conocen «Mi mes». «Igual que en la app» en un widget muestra «Este mes».
- **El día no viaja entre dispositivos.** Sincronizarlo pide una clave nueva en el servidor.
- **Pagos planificados del Panel:** con «Mi mes pasado» enseñan el mes de calendario anterior, no el ciclo.
- El pago quincenal queda fuera.

## Pruebas

`YalaTests/CicloDeCobro/` y `YalaUITests/CicloDeCobro/`.
