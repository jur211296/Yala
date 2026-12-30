---
id: 2026-12-29-paridad-cuentas-corregir-y-eliminar-2
status: done
priority: medium
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/app/alta.ts
  - webapp/src/client/i18n/areas/cuentas.ts
  - webapp/src/worker/escrituraCatalogos.ts
---
# Paridad app y web: Cuentas: corregir el saldo y eliminar (2 de 2)

**Qué gana la persona.** Escribes el saldo que ves en el banco y se ajusta; y puedes eliminar una cuenta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuentas-corregir-y-eliminar-2`: ahí está cada diferencia con su captura.

## Arreglos

### La moneda no se puede cambiar en la web (CTA-21, media)

- **En el iPhone:** Se puede cambiar y convierte el historial, los pagos programados y el saldo, con vista previa.
- **En la web:** La moneda queda fija: «La moneda no se cambia después».
- **Arreglo:** Llevar la conversión del historial a la web, o decir que se hace en el iPhone.
- **Código iPhone:** `Yala/App/Views/Accounts/AccountFormView.swift:717`, `Yala/App/ViewModels/Accounts/AccountFormViewModel.swift:1353`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:704`, `webapp/src/client/i18n/areas/cuentas.ts:22`

### El saldo inicial se pide y se lee distinto (CTA-31, media)

- **En el iPhone:** Al crear, un asistente: en una tarjeta escribes lo que debes, sin signo; vacío empieza en 0; acepta «1,500» y ayuda a calcular el saldo. En el formulario completo el signo se elige a un toque (A favor o Consumido).
- **En la web:** Vacío vale 0. En una tarjeta hay que escribir la deuda en negativo. «1,500» da error.
- **Ejemplo, y prueba de cierre:** Deuda de S/ 300 escrita como 300 al crear una tarjeta: en la app son S/ 300 por pagar; en la web quedan S/ 300 a favor.
- **Arreglo:** En tarjetas preguntar «¿Cuánto debes hoy?» y guardar en negativo; aceptar la coma de miles.
- **Código iPhone:** `Yala/App/ViewModels/Accounts/AccountFormViewModel.swift:723`, `Yala/App/Views/Accounts/AccountFormView.swift:1183`
- **Código Web:** `webapp/src/client/app/alta.ts:51`, `webapp/src/client/i18n/areas/cuentas.ts:39`

### Una cuenta que deja de ser tarjeta conserva sus datos de tarjeta (CTA-47, baja)

- **En el iPhone:** Al cambiar el tipo se borran el límite, el corte y el aviso.
- **En la web:** Se quedan guardados.
- **Ejemplo, y prueba de cierre:** Tarjeta con aviso pasada a «Efectivo» en la web: el aviso y el límite siguen en la cuenta, aunque no se vean.
- **Arreglo:** Vaciar esos datos al cambiar el tipo.
- **Código iPhone:** `Yala/App/ViewModels/Accounts/AccountFormViewModel.swift:1455`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:591`, `webapp/src/worker/escrituraCatalogos.ts:278`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-847)

- **CTA-21.** La moneda se cambia desde la web con las reglas del iPhone (opción A): vista previa del saldo, los pagos y los favoritos, confirmación y un solo paso en la nube. Se bloquea con transferencias o registros de grupos, y si falta el tipo de cambio de un día no cambia nada: la app los descarga, la web no.
- **CTA-31.** Al crear una tarjeta pregunta «¿Cuánto debes hoy en esta tarjeta?»: 300 se guarda como S/ 300 por pagar. Todas aceptan «1,500». La ayuda guiada para calcular el saldo sigue solo en la app: el arreglo pedido no la incluía.
- **CTA-47.** Al dejar de ser tarjeta se vacían el límite, el corte y el aviso.

La nube: `webapp/supabase/web9_07_paridad_cuentas.sql`. Pruebas: `webapp/test/paridad2-cuentas/`.
