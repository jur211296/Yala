---
id: 2026-12-29-paridad-estadisticas-comparar
status: done
priority: medium
area: "web, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Estadisticas.tsx
  - webapp/src/client/app/estadisticas/Distribucion.tsx
  - webapp/src/client/app/estadisticas/Tendencias.tsx
  - webapp/src/worker/lecturas/estadisticas.ts
  - webapp/src/worker/lecturas/tendencias.ts
---
# Paridad app y web: Estadísticas: comparar y proyectar

**Qué gana la persona.** Comparar con el año pasado, ver lo proyectado y la curva por día.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-estadisticas-comparar`: ahí está cada diferencia con su captura.

## Arreglos

### No se puede comparar con el año pasado en Estadísticas (EST-11, media)

- **En el iPhone:** En Resumen, Tendencias y Distribución se elige «Comparado con» el período anterior o el mismo período del año pasado. La elección vale para las tres pestañas y para Reportes.
- **En la web:** Estadísticas siempre compara con el período anterior. Solo Reportes deja elegir, y su elección no llega aquí.
- **Ejemplo, y prueba de cierre:** Diciembre: gasto S/ 2,000; noviembre 1,600; diciembre del año pasado 2,500. La app puede decir +25 % o −20 %; la web solo +25 %.
- **Arreglo:** Añadir el selector a la barra de Estadísticas y pasar la elección a estadisticas.ts y tendencias.ts (la Comparativa ya tiene la regla en comparativa.ts:372).
- **Nota:** Brecha vieja del 17-dic.
- **Código iPhone:** `Yala/App/Views/Statistics/InsightsTabView.swift:518`, `Yala/App/Views/Statistics/TrendsTabView.swift:388`, `Yala/App/Views/Statistics/CategoriesTabView.swift:455`
- **Código Web:** `webapp/src/worker/lecturas/estadisticas.ts:48-71`, `webapp/src/client/app/Estadisticas.tsx:440`

### Falta «Ver proyectado» (EST-12, media)

- **En el iPhone:** En un período en curso, «Ver proyectado» alarga la curva hasta el cierre y dice «Al 31 dic tendrías…» y con qué se estimó (plan, ritmo de gasto o pagos planificados).
- **En la web:** La curva termina hoy y no hay estimación.
- **Ejemplo, y prueba de cierre:** Hoy 29 de diciembre, saldo S/ 2,000 y pago pendiente de S/ 500 el 30: la app dice que al 31 tendrías 1,500; la web no dice nada.
- **Arreglo:** Portar la proyección de la app (ProjectedFlowBuilder). El motor del mes ya está en la web desde el Flujo de caja.
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:432`, `Yala/App/Views/Statistics/TrendsTabView.swift:488`, `Yala/App/Views/Shared/ProjectedFlowViews.swift:1`
- **Código Web:** `webapp/src/client/app/estadisticas/Tendencias.tsx:194-240`

### La curva de saldo sale por mes donde la app la dibuja por día (EST-24, media)

- **En el iPhone:** Va por día mientras el período tenga hasta 92 días con datos; después, por mes.
- **En la web:** En «Este año», «Todo el tiempo» y rangos propios va siempre por mes.
- **Ejemplo, y prueba de cierre:** Rango del 1 al 31 de diciembre: la app dibuja 31 puntos; la web, uno solo, y entonces no pinta gráfica.
- **Arreglo:** Agrupar la curva por día hasta 92 días de datos, sin tocar las barras de Entradas y salidas.
- **Nota:** Brecha vieja del 17-dic («Diciembre entero como rango da 31 puntos»).
- **Código iPhone:** `Yala/App/Logic/StatisticsChartGranularityLogic.swift:47-52`
- **Código Web:** `webapp/src/worker/lecturas/tendencias.ts:140-153`, `webapp/src/client/app/estadisticas/Tendencias.tsx:229`

### La curva del período anterior sale siempre (EST-35, baja)

- **En el iPhone:** Va apagada: se enciende con «Ver el mes anterior».
- **En la web:** Se pinta siempre, con su leyenda.
- **Arreglo:** Disposición distinta; decidir si se quiere el interruptor.
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:614`, `Yala/App/Views/Statistics/TrendsTabView.swift:460`
- **Código Web:** `webapp/src/client/app/estadisticas/Tendencias.tsx:234`

### No dice cuánto cambió tu saldo dentro del período (EST-36, baja)

- **En el iPhone:** Bajo la curva hay una fila con el saldo del inicio, el del final y el cambio entre los dos.
- **En la web:** Dice «Empezaste diciembre con S/ 6,000», y el único porcentaje es contra el mismo día del período anterior.
- **Ejemplo, y prueba de cierre:** Saldo 6,000 al empezar diciembre y 7,500 hoy: la app añade el +25 % del mes; la web no.
- **Arreglo:** Añadir el cambio al lado de «Empezaste… con».
- **Código iPhone:** `Yala/App/Views/Statistics/TrendsTabView.swift:579-592`
- **Código Web:** `webapp/src/client/app/estadisticas/Tendencias.tsx:206-222`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-874)

- **EST-11.** «Comparado con» en la barra, con las dos opciones del iPhone. Vale para las tres pestañas y para Reportes. Los períodos de año no lo eligen. Diciembre 2,000 frente a 1,600 y 2,500 da +25 % o −20 %.
- **EST-12.** «Ver proyectado» en saldo, entradas y salidas, con «Al 31 de diciembre tendrías…» y de dónde sale. Usa el motor del Flujo de caja: el cierre coincide con el que calcula la app en todos los escenarios de `mcp/test/golden/flujo-parity.json`.
- **EST-24.** La curva va por día hasta 92 días de datos y después por mes. Las barras no cambian.
- **EST-35.** Los dos botones del iPhone. En la web, la línea del período anterior viene encendida; encender una quita la otra.
- **EST-36.** Junto a «Empezaste diciembre con S/ 6,000», cuánto cambió: 25 %.

Un pago planificado sin cuenta no baja el saldo proyectado, como en el Flujo de caja y en el Panel del iPhone. En Tendencias del iPhone sí lo baja.

Pruebas: `webapp/test/paridad3-estadisticas-resumen/`.
