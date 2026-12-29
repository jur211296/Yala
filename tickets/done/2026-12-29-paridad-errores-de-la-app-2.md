---
id: 2026-12-29-paridad-errores-de-la-app-2
status: done
priority: high
area: "app, panel, records, scheduled-payments, settings, statistics"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Logic/Calculators/InsightsCalculator.swift
  - Yala/App/Logic/Calculators/PivotTableCalculator.swift
  - Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift
  - Yala/Resources/es.lproj/Localizable.strings
  - Yala/Services/FilterService.swift
---
# Paridad app y web: iPhone: cuentas y avisos que hoy fallan en la app (2 de 2)

**Qué gana la persona.** Aquí la web lo hace bien: borrar un pago no debe borrar tus registros, y una devolución debe restar en los gráficos.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-errores-de-la-app-2`: ahí está cada diferencia con su captura.

## Arreglos

### «Suscripciones» suma el cobro anual entero en la app y su parte mensual en la web (EST-02, alta)

- **En el iPhone:** La celda «Suscripciones · mensual» suma el importe de cada cobro tal cual, aunque sea anual o semanal.
- **En la web:** La tarjeta «Suscripciones… al mes» lleva cada una a su equivalente mensual.
- **Ejemplo, y prueba de cierre:** Netflix S/ 45 al mes y un seguro de S/ 360 al año, los dos como suscripción: la app dice S/ 405 mensual; la web, 45 + 30 = S/ 75 al mes.
- **Arreglo:** En la app: multiplicar por el equivalente mensual (FullFinancialContextBuilder.monthlyMultiplier) y contar solo gastos. La web está bien.
- **Código iPhone:** `Yala/App/Logic/Calculators/InsightsCalculator.swift:976-998`, `Yala/App/Views/Statistics/InsightsTabView.swift:555-562`
- **Código Web:** `webapp/src/worker/lecturas/pagos.ts:266`, `webapp/src/client/app/Estadisticas.tsx:106`, `shared-core/src/logic/recurring.ts:19`

### Un ingreso con etiqueta sale en negativo en la app (EST-50, media)

- **En el iPhone:** Al desglosar por etiqueta, moneda o necesidad, los importes se tratan siempre como gasto: bajo «Ingresos» salen con el signo cambiado y el color del cambio al revés.
- **En la web:** Dentro de «Ingresos» se tratan como ingresos.
- **Ejemplo, y prueba de cierre:** Sueldo de S/ 3,000 con la etiqueta «Trabajo»; niveles Ingresos y gastos › Etiqueta: la app dice Trabajo −3,000; la web, 3,000.
- **Arreglo:** En la app: que esos niveles hereden el lado de la fila de arriba, como la web.
- **Código iPhone:** `Yala/App/Logic/Calculators/PivotTableCalculator.swift:283`, `Yala/App/Logic/Calculators/PivotTableCalculator.swift:287-291`, `Yala/App/Logic/Calculators/PivotTableCalculator.swift:307`, `Yala/App/Logic/Calculators/PivotTableCalculator.swift:311`
- **Código Web:** `webapp/src/worker/lecturas/comparativa.ts:135-158`

### «Nota contiene…» distingue tildes en la app y en la web no (REG-27, media)

- **En el iPhone:** Buscar «cafe» no encuentra «Café».
- **En la web:** Buscar «cafe» encuentra «Café».
- **Ejemplo, y prueba de cierre:** Nota «Café con Ana»: filtrar por «cafe» da 0 registros en la app y 1 en la web.
- **Arreglo:** En la app, comparar sin tildes, como ya hace Buscar.
- **Código iPhone:** `Yala/Services/FilterService.swift:339`
- **Código Web:** `webapp/src/worker/lecturas/registros.ts:132`, `webapp/src/worker/lecturas/registros.ts:242`

### La hoja de detalle explica la tasa de entrada con otro texto (PANEL-50, baja)

- **En el iPhone:** «El tipo de cambio de entrada es un promedio de todos tus registros en esa moneda, no el de cada compra por separado.»
- **En la web:** «El tipo de cambio de entrada es el del dinero que todavía tienes: lo que gastaste sale de lo que entró primero.»
- **Arreglo:** App: usar el texto de la web. La app también descuenta primero lo que entró primero, así que su texto describe una cuenta que ya no hace.
- **Código iPhone:** `Yala/App/Views/Panel/Sheets/FXPnLDetailSheet.swift:167`, `Yala/Resources/es.lproj/Localizable.strings:737`
- **Código Web:** `webapp/src/client/i18n/areas/divisas.ts:85`

### Editar una compra en la app puede mover un poco la cuota; en la web casi no (PAGO-64, baja)

- **En el iPhone:** Al abrir «Editar cuotas», la TEA se redondea a 2 decimales y al guardar se queda así.
- **En la web:** La TEA se redondea a 4 decimales.
- **Ejemplo, y prueba de cierre:** S/ 20,000 en 36 cuotas de S/ 572.22 según el banco. Editas solo la primera cuota. App: cuota S/ 572.18 e interés S/ 598.45. Web: cuota S/ 572.22 e interés S/ 599.94. Medido con el cálculo de la web.
- **Arreglo:** En la app, no reescribir la tasa si la persona no la tocó.
- **Nota:** Fallo de la app, no de la web.
- **Código iPhone:** `Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift:581-582`, `Yala/App/Logic/Helpers/MontoEditableLocal.swift:21`
- **Código Web:** `webapp/src/client/app/Cuotas.tsx:596`, `webapp/src/worker/escrituraCuotas.ts:66`

### La app aún dice que la web es solo de lectura (AJU-33, baja)

- **En el iPhone:** Tras vincular: «Safari ya muestra tu Yala, en lectura».
- **En la web:** La web crea, edita y borra.
- **Arreglo:** Quitar «en lectura» en los 16 idiomas de la app.
- **Código iPhone:** `Yala/Resources/es.lproj/Localizable.strings:10009`
- **Código Web:** `webapp/src/worker/escrituraMovimientos.ts:427`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-830)

- **EST-02.** «Suscripciones» suma lo que cuesta cada una al mes y solo gastos: 45 + 30 = 75. La cifra que lee Yala IA, igual.
- **EST-50.** Etiqueta, moneda y necesidad heredan el lado de la fila de arriba: Trabajo 3,000.
- **REG-27.** «Nota contiene…» no distingue tildes, en Registros y en las tartas del Panel.
- **PANEL-50.** La nota de la tasa de entrada dice lo mismo que la web, en los 16 idiomas.
- **PAGO-64.** «Editar cuotas» guarda la TEA exacta si no la tocas: la cuota sigue en 572.22.
- **AJU-33.** El aviso de navegador vinculado ya no dice «en lectura», en los 16 idiomas.

Pruebas: `YalaTests/ParidadIphone/` y `webapp/test/paridad-iphone/`.
