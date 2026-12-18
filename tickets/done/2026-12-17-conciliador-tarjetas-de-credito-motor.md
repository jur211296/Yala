---
id: 2026-12-17-conciliador-tarjetas-de-credito-motor
status: done
priority: medium
area: accounts
created: 2026-12-17
updated: 2026-12-17
source: Pedido de Jürgen del 17-dic-2026 en el chat de Frank («si obvio»), card YAL-565. Parte 1 de 2; la 2 (pantallas y encenderlo) es YAL-566.
---
# Conciliador en tarjetas de crédito · Parte 1: ciclo de corte, dos monedas y cuotas (motor)

## Qué cambia para la persona

Todavía nada visible: la fila «¿No cuadra con tu banco?» sigue apagada en las tarjetas (`ConciliadorLogica.ofreceConciliar`).
Lo que queda listo para la parte 2:

- En una tarjeta con día de corte se concilia el **ciclo** de la tarjeta (del día siguiente al corte anterior hasta el día
  de corte), no el mes. Sin día de corte, el mes de siempre.
- En una tarjeta en S/ y US$ (principal + línea) el estado de cuenta se sube **una vez** y cada moneda se compara con su
  línea, con su propio saldo.
- Las cuotas que el banco lista cada mes («CUOTA 02/06») de una compra que ya está en Yala salen **desmarcadas** como
  «Ya registrada en cuotas», fuera de lo que falta y del saldo.
- El pago a la tarjeta coincide con la transferencia que ya está en Yala.

## Qué se hizo

- `Yala/App/Logic/Conciliador/ConciliadorTarjeta.swift` (nuevo, lógica pura): período por ciclo con
  `CreditCardStatementLogic` (`periodo(que:)`, `periodoPorDefecto`, `periodosElegibles`, `fechaDelAjuste`,
  `pagoDelPeriodo`), reparto por moneda (`repartir`, `conciliar` por línea) y lectura del texto de una cuota
  (`marcaDeCuota`).
- `ConciliadorMotor.conciliar`: dos parámetros nuevos con valor por defecto (`cuotasAnteriores`, `pagoDelPeriodo`), dos
  grupos nuevos en el resultado (`cuotasRegistradas`, `comprasEnCuotasSinFila`), `Pareja.enCuotas` y `RegistroYala.cuotas`.
  `saldoFinal` acepta `cuotasMarcadas` (vacío por defecto).
- `ConciliadorLogica`: `pantalla(… monedasCuenta:resultados:)` para varias líneas (la de una moneda delega en ella) y
  `esAjuste(tipo:)`.
- `ConciliadorModelo`: resuelve el grupo de líneas de la cuenta (`lineas(de:context:)`, abierta desde la principal o
  desde una línea), un resultado por línea (`resultados`; `resultado` sigue siendo el de la principal), cada fila se guarda
  en su línea, `cuotasMarcadas`, `saldoFinal(_:)` por línea, `Resumen.lineas` y `ajustar(linea:context:)`. Las vistas
  compilan sin cambios.
- `ConciliadorSemillaUITest`: perfil `-uitest-conciliador tarjeta` («PRUEBA Visa» S/ con corte el 20 y pago el 10, su
  línea «PRUEBA Visa US$», «PRUEBA Ahorros», una compra en 6 cuotas del ciclo anterior, un pago a la tarjeta y lo leído:
  consumo y pago que coinciden, «CUOTA 02/06», faltante en S/, consumo en US$ que coincide, faltante en US$ y un taxi fuera
  del ciclo).

## Lo que necesita la parte 2 (forma de los datos)

- **Período**: `ConciliadorTarjeta.periodoPorDefecto(statementDay:paymentDay:)` y `periodosElegibles(…)` con los días de
  la PRINCIPAL; `ConciliadorModelo(cuenta:mes:…)` recibe ese intervalo en `mes` (el nombre se quedó).
- **Por línea**: `modelo.resultados: [ConciliadorTarjeta.ResultadoLinea]` (`linea.id` = `shortcutID`, `linea.moneda`,
  `resultado`), principal primero; `modelo.lineas: [Account]` en el mismo orden. `modelo.saldoFinal(resultado)` da el saldo
  de cada línea con lo marcado. Los ids de las filas son únicos entre líneas: `marcadas`, `corregidos` y `cuotasMarcadas`
  son conjuntos globales.
- **Cuotas**: `resultado.cuotasRegistradas: [CuotaRegistrada]` (`banco`, `compra` —el `RegistroYala` con `cuotas`—,
  `numero` opcional, `de`), desmarcadas (`cuotasMarcadas` vacío). `coinciden` puede traer parejas con `enCuotas == true`
  (compra del período con su cuota). `comprasEnCuotasSinFila` son compras del período cuya cuota no llega en este estado.
- **Cierre**: `resumen.lineas: [ResumenLinea]` (saldo y `ofreceAjuste(destino:)` por línea) y `ajustar(linea:context:)`.
  `ajustar(context:)` sigue ajustando la principal.
- Textos: ninguno nuevo; «Ya registrada en cuotas» y los demás van con la parte 2 (`ConciliadorTexto`).

## Decidido sin consultar

- **Cuadre con cuotas, en el modelo de Yala**: Yala guarda la compra en cuotas entera el día de la compra, así que el saldo
  del banco se reexpresa igual: una cuota de una compra de antes no suma; la compra del período emparejada con su cuota suma
  el total de Yala; la compra del período sin fila cuenta entera en los dos lados. Así «cuadra» significa lo mismo que en
  una cuenta normal y el ajuste no corrige una diferencia que solo es de calendario de cuotas.
- **Qué es una cuota**: hace falta la palabra (CUOTA/CUOTAS/CUO/CTA con números; sin números solo CUOTA/CUOTAS: «CTA»
  suelto es también «cuenta»), el mismo número de cuotas si el banco lo escribe y el monto de esa cuota en el plan de Yala
  con la tolerancia del motor. Con varias compras posibles gana la de nombre parecido; con una sola se acepta sin nombre;
  con varias y ninguna de nombre parecido no se adivina (queda como «falta»).
- **Orden de las pasadas**: las filas con «CUOTA» esperan a después del monto exacto, para que una compra que el banco lista
  entera y además su «CUOTA 01» no cuente dos veces.
- **El pago y las transferencias**: la lectura firma consumo negativo y pago positivo, y la pata de la tarjeta de una
  transferencia es positiva: emparejan. Pero el conciliador de 2.4 dejaba TODA transferencia fuera del emparejado
  (`balanceAdjustmentType = "transfer"` contaba como ajuste), así que la fila del banco salía como «falta», lista para
  registrarse dos veces. Ahora `ConciliadorLogica.esAjuste(tipo:)` excluye solo saldo inicial, ajustes y «te deben»: el
  arreglo vale también en cuentas normales.
- **Una cuenta normal con líneas** (multimoneda, no tarjeta) también se concilia por línea: es el mismo grupo de líneas y el
  mismo reparto.
- **Ciclo por defecto el día de corte**: el ciclo de hoy aún no cerró, se ofrece el anterior.

## Contradicciones con el encargo

- El encargo nombra `ConciliadorMotor.comparar`: en 2.4 se llama `conciliar`. Se extendió `conciliar`.
