---
id: 2026-12-29-paridad-formato-de-montos
status: done
priority: medium
area: "web, settings, statistics"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/FilaRegistro.tsx
  - webapp/src/client/app/Monto.tsx
  - webapp/src/client/app/Reportes.tsx
  - webapp/src/client/app/estadisticas/Grafica.tsx
  - webapp/src/client/app/format.ts
  - webapp/src/client/i18n.ts
---
# Paridad app y web: Los montos se escriben igual

**Qué gana la persona.** Cada registro con sus céntimos, dólares de cada país con su símbolo, y el signo menos en el mismo sitio.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-formato-de-montos`: ahí está cada diferencia con su captura.

## Arreglos

### Con menos decimales, la web redondea también cada registro (AJU-02, media)

- **En el iPhone:** Los decimales elegidos valen en totales y gráficas; cada registro muestra siempre 2.
- **En la web:** Los decimales elegidos valen para todo, también para cada registro.
- **Ejemplo, y prueba de cierre:** «Sin decimales», gasto de 12.50. App: S/ 12.50. Web: S/ 13.
- **Arreglo:** Dar a Monto una opción de precisión completa y usarla en registros, detalle, gastos de grupo, cuotas, metas, pagos y Bandeja.
- **Código iPhone:** `Yala/App/Views/Settings/PersonalizationSettingsView.swift:270`, `Yala/App/Views/Settings/PersonalizationSettingsView.swift:275`, `Yala/App/Views/Records/Components/RecordRowView.swift:124`, `Yala/App/Views/Records/Components/RecordRowView.swift:367`
- **Código Web:** `webapp/src/client/app/format.ts:30`, `webapp/src/client/app/FilaRegistro.tsx:61`, `webapp/src/client/app/FilaRegistro.tsx:220`

### Dólares de distintos países se ven igual (AJU-16, baja)

- **En el iPhone:** Cada moneda tiene su símbolo: C$, A$, NZ$, S$, HK$, RD$, B/.
- **En la web:** Todas esas salen como «$»; y PAB, CHF y KES con su código.
- **Ejemplo, y prueba de cierre:** Cuentas de 100 CAD y 100 USD. App: C$ 100.00 y $ 100.00. Web: $ 100.00 y $ 100.00.
- **Arreglo:** Usar la tabla de símbolos de la app en lugar de la del navegador, como ya se hace con «S/».
- **Nota:** Medido con las 54 monedas en español de Perú: 15 distintas.
- **Código iPhone:** `Yala/Utils/CurrencyUtils.swift:200`, `Yala/Utils/CurrencyUtils.swift:217`, `Yala/Utils/CurrencyUtils.swift:222`, `Yala/Utils/CurrencyUtils.swift:247`
- **Código Web:** `webapp/src/client/app/format.ts:41`, `webapp/src/client/app/format.ts:44`

### El signo menos va en otro sitio (AJU-44, baja)

- **En el iPhone:** S/ -20.00 (y S/ +20.00).
- **En la web:** −S/ 20.00 (y +S/ 20.00).
- **Ejemplo, y prueba de cierre:** Gasto de 20 soles. App: S/ -20.00. Web: −S/ 20.00.
- **Arreglo:** Poner el signo tras el símbolo, como la app.
- **Código iPhone:** `Yala/Utils/CurrencyFormattingHelper.swift:70`, `Yala/Utils/CurrencyFormattingHelper.swift:76`
- **Código Web:** `webapp/src/client/app/format.ts:34`, `webapp/src/client/app/format.ts:65`

### El símbolo cambia de lado según el idioma (AJU-45, baja)

- **En el iPhone:** Siempre delante y con espacio, en todos los idiomas.
- **En la web:** Sigue la costumbre del idioma: detrás en español de España, pegado en inglés.
- **Ejemplo, y prueba de cierre:** 1234.50 euros en español de España. App: € 1.234,50. Web: 1.234,50 €.
- **Arreglo:** Elegir una de las dos formas para ambos.
- **Código iPhone:** `Yala/Utils/CurrencyFormattingHelper.swift:76`
- **Código Web:** `webapp/src/client/app/format.ts:41`

### Puntos y comas salen de sitios distintos (AJU-46, baja)

- **En el iPhone:** De la región del teléfono.
- **En la web:** Del idioma elegido en la web.
- **Ejemplo, y prueba de cierre:** iPhone con región España y Yala en español. App: 1.234,50. Web: 1,234.50.
- **Arreglo:** Aceptarlo, o usar la región del navegador.
- **Código iPhone:** `Yala/Utils/CurrencyFormattingHelper.swift:32`
- **Código Web:** `webapp/src/client/i18n.ts:192`

### Las cifras cortas de las gráficas se escriben distinto (AJU-47, baja)

- **En el iPhone:** 1.5K en los ejes y 10.5k en tablas.
- **En la web:** Según el idioma: «1.5 K» o «1,5 mil».
- **Ejemplo, y prueba de cierre:** 1500 en español de España. App: 1.5K. Web: 1,5 mil.
- **Arreglo:** Usar un solo formato.
- **Código iPhone:** `Yala/Utils/CompactNumberFormat.swift`
- **Código Web:** `webapp/src/client/app/estadisticas/Grafica.tsx:60`

### El porcentaje de cambio se redondea distinto (EST-52, baja)

- **En el iPhone:** Por debajo del 10 % lleva un decimal, y por encima de 999 % dice «> 999 %». Un cambio de menos de 1 % sale en gris.
- **En la web:** Siempre sin decimales y sin tope. Menos de 0.5 % se lee «igual».
- **Ejemplo, y prueba de cierre:** De S/ 1,000 a 1,045: la app dice 4.5 %; la web, 5 %. De S/ 10 a 200: «> 999 %» y «1,900 %». De 1,000 a 1,004: 0.4 % y «igual».
- **Arreglo:** Copiar los umbrales de ComparisonChange.percentText.
- **Código iPhone:** `Yala/App/Logic/ComparisonPhraseLogic.swift:146-155`
- **Código Web:** `webapp/src/client/app/Reportes.tsx:288-299`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Hecho en la web (YAL-825). Decisión de Jürgen del 29-dic: la forma de la app en todo, con los separadores de la región del navegador.

AJU-02, 16, 44, 45, 46, 47 y EST-52, un caso por diferencia en `webapp/test/paridad-nuevo-registro-y-montos/formato.test.ts`.
