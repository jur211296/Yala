---
id: 2026-11-28-textos-grandes-tendencias-y-aproximados
title: Texto grande en Tendencias y Flujo de caja, «≈» en el Resumen, primera fila del filtro de categorías y aviso de ejemplo en los 16 idiomas
status: done
priority: medium
area: estadisticas
version: "2.3"
created: 2026-11-28
updated: 2026-11-29
---

# Texto grande en Tendencias y Flujo de caja, «≈» en el Resumen, primera fila del filtro de categorías y aviso de ejemplo

Cuatro hallazgos que dejaron fuera los cierres de «Arreglos 2.3 (2 de 3)», del lote del Resumen, del filtro de categorías
de Registros y de «Avisos del banco» (decisión de Jürgen del 28-nov, encolado al final de la cola).

## Hecho

1. **Tendencias con texto al máximo.**
   - La cifra del saldo va sola a todo lo ancho y la variación («+2.8 % vs oct.») debajo: antes iba en fila y la cifra
     se cortaba («S/8…75»).
   - Las tarjetas de «Entradas y salidas» se quedan en el tamaño de texto por defecto, como la gráfica de arriba en la
     misma pestaña: el eje de fechas se pisaba («1 no8 n15…») y la cabecera quedaba en «S/…». Con el mayor tamaño que
     no es de accesibilidad, «22 nov» aún pisaba «29 nov» en el iPhone SE. El título de la sección sigue creciendo.
   - «Gasto por día de la semana»: con texto de accesibilidad solo lleva cifra la barra del día más caro (la que cuenta
     la frase de debajo); los siete importes se pisaban. VoiceOver sigue leyendo los siete.
2. **Flujo de caja con texto al máximo.**
   - El icono de cada línea sube encima del nombre, y el nombre no pasa de `accessibility2`: a su lado,
     «Mantenimiento», «Supermercados» o «Restaurantes» se partían con guion, y con texto al máximo «Mantenimiento» pide
     ~340 pt donde la tarjeta del SE tiene ~290.
   - En el detalle de una línea, el mes («noviembre de 2026») va solo y las flechas debajo: entre ellas se partía
     («noviem-bre»).
3. **Filtro de categorías de Registros.** Al elegir una categoría, la hoja baja lo justo para que sus subcategorías
   quepan enteras sobre «Listo» y se para en el borde de una fila: la de arriba se ve entera o no se ve. Antes bajaba
   hasta el final y, según el alto del iPhone, dejaba una fila cortada bajo la barra de la hoja. Medido en el SE:
   `ScrollGeometry.containerSize` ya viene sin las barras y `ScrollPosition.scrollTo(y:)` cuenta desde debajo de la
   barra de arriba. En el SE con la semilla corta, «hasta el final» ya caía en un borde: el corte no se reproduce ahí.
4. **Aviso de ejemplo en el idioma de la app**, en los 16 idiomas, también los de los bancos de Perú. La prueba sigue
   leyendo el original en español (las reglas del lector solo entienden español), con el mismo importe, comercio y
   tarjeta, así que el resultado casa con lo que se ve.

Con el tamaño de texto normal no cambia nada: cada arreglo va solo con tamaños de accesibilidad (comprobado con capturas
antes y después en el iPhone SE).

## Pendiente: «≈» en el Resumen (punto 2 del encargo)

No se hizo: pide tocar tres ficheros fuera del encargo y una decisión.

- El total de gastos hormiga lo pinta `InsightsTabView.antExpensesCard` con `AmountText` sin `isEstimate`; el cálculo
  (`AntExpensesCalculator.calculate`, llamado desde `InsightsCalculator`) recibe importes ya convertidos y no sabe de la
  calidad de la tasa.
- Lo que falta pagar sale de `InsightsCalculator.calculateCommitments` con `convertedAmount`, que no usa
  `convertChecked`.
- Lo gastado de un presupuesto sale de `BudgetsViewModel.calculateSpending`, y **Planificación tampoco lo marca con
  «≈»**: marcarlo solo en el Resumen haría que la misma cifra salga con marca en un sitio y sin ella en otro.

Plan: `convertChecked` + `ApproximateMarkThreshold` en los tres cálculos (hormiga, pendientes y gastado del
presupuesto), un `isApproximate` en `AntExpensesSummary`, `Commitments` y `BudgetAtRisk`, y pintarlo en el Resumen y en
Planificación a la vez. El ritmo de los hormiga se queda sin «≈» (decisión 31).

## Pruebas

- `YalaTests/TextosGrandesTendenciasYAproximados/`: cableado de Tendencias y Flujo de caja, la regla de la fila entera y
  el aviso de ejemplo en los 16 idiomas (las mismas piezas en lo que se ve y en lo que se lee; las reglas siguen leyendo
  el original).
- `YalaUITests/TextosGrandesTendenciasYAproximados/TextosGrandesRegresionUITests`: texto al máximo en Tendencias y en el
  detalle de línea, la fila entera del filtro de categorías y el aviso en inglés.
- `YalaTests/AvisosCorreosBancoRestos/`: el cableado de la pantalla del banco, al día.
- `YalaTests/FiltroCategoriaDetent/`: su prueba de cableado fijaba «hasta el final» (`scrollTo(edge: .bottom)`); ahora
  fija la regla nueva. Fuera del `toca:` del encargo, pero sin ella el gate quedaba en rojo por el propio arreglo.

## Encontrado y no tocado

- Con texto al máximo, el grupo de categoría del mes del Flujo de caja («Alimen-tación», «Hogar») también se parte:
  vive en `DetalleMes/FlujoDetalleMesGrupoView.swift`, fuera del encargo.
- Tendencias con texto al máximo: el título de «Tu mes en pocas palabras» / «Tendencias» de la tarjeta de consejos se
  parte («Tenden-cias») y el selector «Total · Por cuenta · Por moneda» de «Entradas y salidas» se corta («To…»).
- La rejilla del filtro de categorías parte «Entretenimien-to» a tamaño normal en el SE.
- Tras «Probar» en «Tu banco o app», el texto del ejemplo pasa a una sola línea cortada («…en CAFE CENTR…»); ya pasaba antes.
