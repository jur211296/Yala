---
id: 2026-12-29-paridad-cuentas-formulario-y-detalle-1
status: done
priority: medium
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/i18n/areas/cuentas.ts
  - webapp/src/worker/escrituraCatalogos.ts
  - webapp/src/worker/lecturas/cuentas.ts
---
# Paridad app y web: Cuentas: crear con ayuda y ver el detalle (1 de 2)

**Qué gana la persona.** Asistente, número de cuenta, gráfica de entradas y salidas y los mismos textos.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuentas-formulario-y-detalle-1`: ahí está cada diferencia con su captura.

## Arreglos

### No está la gráfica de entradas y salidas ni la comparación con el período anterior (CTA-38, media)

- **En el iPhone:** Gráfica «Entradas y salidas» y porcentaje frente al período anterior en gastos y categorías.
- **En la web:** Solo el saldo por día y las categorías, sin comparación.
- **Arreglo:** Calcular el período anterior y pintar la gráfica que ya existe en Estadísticas.
- **Código iPhone:** `Yala/App/Views/Accounts/AnalisisCuenta/AccountAnalysisCharts.swift:45`, `Yala/App/Views/Accounts/AnalisisCuenta/AccountAnalysisCharts.swift:65`
- **Código Web:** `webapp/src/worker/lecturas/cuentas.ts:344`, `webapp/src/client/app/CuentaDetalle.tsx:282`

### La web no tiene el número de cuenta (CTA-29, baja)

- **En el iPhone:** En editar cuenta: el número de cuenta (sus últimos 4 dígitos eligen la cuenta al leer capturas y avisos) y las reglas de captura.
- **En la web:** No hay número de cuenta. Las reglas de captura se editan en Ajustes, en correo y alertas, no al editar la cuenta.
- **Arreglo:** Añadir los dos campos al formulario.
- **Nota:** La web usa las reglas al leer correos del banco, pero no deja editarlas aquí.
- **Código iPhone:** `Yala/App/Views/Accounts/AccountFormView.swift:672`, `Yala/App/Views/Accounts/CuentaSolaAlLeer/CuentaSolaReglasSection.swift:12`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:533`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-869)

- **CTA-38.** El detalle trae «Entradas y salidas», por día o por mes, y cuánto cambiaron el neto y lo gastado frente al período anterior hasta hoy.
- **CTA-29.** Al editar están el número de cuenta y las reglas de captura.

Pruebas: `webapp/test/paridad3-cuentas/`. Capturas: `capturas/2026-12-30-paridad3-cuentas/`. Se ve cuando Dan despliegue la web.
