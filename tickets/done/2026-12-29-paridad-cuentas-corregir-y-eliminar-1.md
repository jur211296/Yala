---
id: 2026-12-29-paridad-cuentas-corregir-y-eliminar-1
status: done
priority: high
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/app/alta.ts
  - webapp/src/client/i18n/areas/cuentas.ts
  - webapp/src/worker/escrituraCatalogos.ts
  - webapp/supabase/web6_01_escritura_personal.sql
---
# Paridad app y web: Cuentas: corregir el saldo y eliminar (1 de 2)

**Qué gana la persona.** Escribes el saldo que ves en el banco y se ajusta; y puedes eliminar una cuenta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuentas-corregir-y-eliminar-1`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### El saldo no se puede corregir en la web después de crear la cuenta (CTA-20, alta)

- **En el iPhone:** «Editar el saldo»: enseña la diferencia y la corrige con un ajuste con fecha o cambiando el saldo inicial.
- **En la web:** El saldo solo se escribe al crear.
- **Ejemplo, y prueba de cierre:** Yala dice S/ 500 y el banco S/ 480: en la app escribes 480 y se crea un ajuste de −S/ 20; en la web no hay dónde.
- **Arreglo:** Añadir el ajuste de saldo al editar, con las dos formas de la app.
- **Nota:** Si falla el saldo inicial al crear, la web manda al iPhone.
- **Código iPhone:** `Yala/App/Views/Accounts/AccountFormView.swift:1431`, `Yala/App/Views/Accounts/AccountFormView.swift:1265`, `Yala/App/Views/Accounts/AccountFormView.swift:403-490`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:715`, `webapp/src/client/app/CuentaDetalle.tsx:545`, `webapp/src/client/app/CuentaDetalle.tsx:575-582`, `webapp/src/client/app/Registros.tsx:734`, `webapp/src/worker/escrituraCatalogos.ts:312`

### Un límite escrito con coma de miles se guarda mal (CTA-30, alta)

- **En el iPhone:** Lee «8,000» según el formato de tu región: ocho mil.
- **En la web:** Cambia la coma por punto: «8,000» se guarda como 8.
- **Ejemplo, y prueba de cierre:** Escribir 8,000 como límite: la app guarda S/ 8,000.00; la web, S/ 8.00, y con S/ 400 de deuda dice 5,000 % usado en vez de 5 %.
- **Arreglo:** Leer el límite con el mismo lector de montos del formato de la persona y rechazar lo dudoso.
- **Nota:** En la app depende de la región del teléfono (con Perú o México, la coma separa miles).
- **Código iPhone:** `Yala/App/Logic/AccountFormUXLogic.swift:241`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:570`

### No se puede eliminar una cuenta desde la web (CTA-19, media)

- **En el iPhone:** «Eliminar cuenta», con la opción de mover a otra cuenta o borrar lo que tiene dentro.
- **En la web:** Solo se puede archivar.
- **Arreglo:** Añadir «Eliminar cuenta» con las dos opciones y una función nueva en la nube.
- **Código iPhone:** `Yala/App/Views/Accounts/AccountFormView.swift:1059`, `Yala/App/Views/Accounts/AccountRemovalSheet.swift:57`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:791`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-847)

- **CTA-20.** Editar cuenta trae «Tu saldo»: escribes 480, dice que la diferencia es −S/ 20 y la corrige con un registro de ajuste con fecha o cambiando el saldo de partida, como en el iPhone. En una tarjeta, una moneda a la vez. Si el saldo inicial falla al crear, ya no manda al iPhone: se pone al editar.
- **CTA-30.** «8,000» se guarda como 8,000. Lo que se lee de dos maneras según tu región («8.000» en Perú) se rechaza con un aviso.
- **CTA-19.** «Eliminar cuenta», con mover a otra cuenta (y cómo queda su saldo) o borrar los registros, con las reglas de `AccountRemovalLogic`. También una línea de una tarjeta.

La nube: `webapp/supabase/web9_07_paridad_cuentas.sql` (no se tocó web6_01). Pruebas: `webapp/test/paridad2-cuentas/`.
