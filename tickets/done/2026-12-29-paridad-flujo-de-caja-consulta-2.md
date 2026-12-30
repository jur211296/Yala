---
id: 2026-12-29-paridad-flujo-de-caja-consulta-2
status: done
priority: medium
area: "web, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/FlujoDeCaja.tsx
  - webapp/src/worker/lecturas/flujo.ts
---
# Paridad app y web: Flujo de caja: verlo completo (2 de 2)

**Qué gana la persona.** Ya se puede consultar en la web; falta abrir cada línea, sus pagos y las gráficas.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-flujo-de-caja-consulta-2`: ahí está cada diferencia con su captura.

**La lectura ya está en `2.4`** (PR 1764), pero necesita `webapp/supabase/web8_04_flujo_lectura.sql` aplicado y un despliegue para verse.

## Arreglos

### Faltan las gráficas de ahorro y de gastos por revisar (EST-67, media)

- **En el iPhone:** La hoja «Gráficas» tiene «Saldo estimado», «Ahorro mensual» contra tu plan, «Gastos por revisar» y un comentario, por reglas o con IA (Pro).
- **En la web:** Está la gráfica de cierres. No hay ahorro contra el plan, ni dónde te pasas de media, ni comentario con IA.
- **Arreglo:** Añadir «Gastos por revisar» y «Ahorro mensual».
- **Nota:** El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowChartsSheet.swift:270`, `Yala/App/Views/Reports/CashFlow/CashFlowChartsSheet.swift:560`, `Yala/App/Views/Reports/CashFlow/CashFlowChartsSheet.swift:641`, `Yala/App/Views/Reports/CashFlow/CashFlowChartsSheet.swift:473`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:175-225`, `webapp/src/client/app/FlujoDeCaja.tsx:469-474`

### No dice en cuánto cerrará cada categoría a tu ritmo (EST-70, baja)

- **En el iPhone:** En el mes en curso, cada línea de gasto añade «Cierras en ~S/ 640» o un rango y si queda sobre lo planeado.
- **En la web:** Solo lo que llevas y lo que falta del plan.
- **Arreglo:** Portar PrediccionGasto.
- **Nota:** El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:406-420`, `Yala/App/Logic/PrediccionGasto/PrediccionGasto.swift:1`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:289-306`

### No explica los límites en otra moneda (EST-71, baja)

- **En el iPhone:** Un límite en dólares enseña su monto original, el tipo de cambio del mes y «Cómo se convierte».
- **En la web:** Solo el importe convertido.
- **Arreglo:** Añadir la nota bajo la categoría.
- **Nota:** El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:308-340`, `Yala/App/Views/Reports/CashFlow/CashFlowCellDetailSheet.swift:172`, `Yala/App/Views/Reports/CashFlow/PagosDeLinea/FlujoComoSeConvierteSheet.swift:96`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:278-325`

### La cifra de arriba y las ayudas son otras (EST-72, baja)

- **En el iPhone:** La cifra grande es con cuánto terminas el mes elegido, con «?», guía de tres pasos y gesto de deslizar para cambiar de mes.
- **En la web:** La cifra grande es con cuánto terminarías el último mes del plan. Sin «?» ni guía.
- **Ejemplo, y prueba de cierre:** Mes elegido diciembre, plan hasta junio: la app abre con el cierre de diciembre; la web, con el de junio.
- **Arreglo:** Decidir cuál es la cifra principal; añadir el «?».
- **Nota:** El Flujo de caja entró en la web el 29-dic, solo para consultar. Se verá cuando se aplique su SQL y se despliegue.
- **Código iPhone:** `Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift:184-240`, `Yala/App/Views/Reports/CashFlow/CashFlowTableView.swift:61`, `Yala/App/Views/Reports/CashFlow/CashFlowTableView.swift:80`
- **Código Web:** `webapp/src/client/app/FlujoDeCaja.tsx:432-441`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-30 (YAL-862). Pruebas en `webapp/test/paridad2-flujo-consulta/`.

- **EST-67** «Ahorro mensual» contra el plan y «Gastos por revisar» con su frase. El comentario con IA no estaba en el arreglo y no se hizo.
- **EST-70** `PrediccionGasto` portado (`webapp/src/worker/lecturas/flujoPrediccion.ts`), con los casos de `PrediccionGastoTests.swift`: «Cierras en ~S/ 511.55 · S/ 0.35 sobre lo planeado», el rango con poca historia y desde cuándo si aún no la hay.
- **EST-71** El original en su moneda bajo la línea, la nota del mes («Incluye 2 límites en USD…») y «Cómo se convierte» en el detalle.
- **EST-72** La cifra grande es con cuánto terminas el mes elegido, como en el iPhone, con «?» y flechas para cambiar de mes. La del último mes del plan pasó a la gráfica de cierres. La guía de tres pasos no se portó: en el iPhone solo sale al crear el plan, y la web aún no lo crea.
