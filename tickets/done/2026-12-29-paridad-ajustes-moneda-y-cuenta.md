---
id: 2026-12-29-paridad-ajustes-moneda-y-cuenta
status: done
priority: high
area: "web, settings"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Configurar.tsx
  - webapp/src/client/app/Divisas.tsx
  - webapp/src/client/app/preferencias.ts
  - webapp/src/worker/app.ts
  - webapp/src/worker/lecturas/preferencias.ts
  - webapp/src/worker/onboarding.ts
---
# Paridad app y web: Ajustes: moneda, vaciar datos y eliminar la cuenta

**Qué gana la persona.** Lo que hoy obliga a abrir el iPhone, con sus mismas confirmaciones.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-ajustes-moneda-y-cuenta`: ahí está cada diferencia con su captura.

## Arreglos

### No puedes vaciar tus datos ni eliminar tu cuenta (AJU-06, alta)

- **En el iPhone:** «Vaciar datos» (con copia antes) y «Eliminar mi cuenta».
- **En la web:** No hay ninguna de las dos.
- **Arreglo:** Añadir eliminar cuenta con doble confirmación; vaciar datos, después.
- **Nota:** Quien se da de alta en la web y no tiene iPhone no puede borrar su cuenta por sí mismo.
- **Código iPhone:** `Yala/App/Views/Settings/UserDataResetView.swift:107`, `Yala/App/Views/Profile/YalaAccountView.swift:287`
- **Código Web:** `webapp/src/client/app/Configurar.tsx:509`

### No puedes cambiar tu moneda principal ni las secundarias (AJU-05, media)

- **En el iPhone:** Eliges la principal (con vista previa y confirmación) y hasta 2 secundarias.
- **En la web:** Solo las enseña, con «Se eligen en el iPhone».
- **Arreglo:** Añadir los dos selectores en la web con la misma confirmación.
- **Nota:** Hay que comprobar qué recalcula el iPhone al cambiar la principal antes de permitirlo en la web.
- **Código iPhone:** `Yala/App/Views/Settings/CurrencySettingsView.swift`, `Yala/App/Views/Settings/CurrencyChangeConfirmSheet.swift`, `Yala/App/Views/Settings/SecondaryCurrencyPickerSheet.swift:17`, `Yala/App/Views/Settings/CurrencySettingsView.swift:197`, `Yala/App/Views/Settings/CurrencySettingsView.swift:109`
- **Código Web:** `webapp/src/client/app/Divisas.tsx:139`, `webapp/src/client/i18n/areas/divisas.ts:75`, `webapp/src/worker/lecturas/preferencias.ts:230`, `webapp/src/client/app/Divisas.tsx:203`

### No puedes pasar entre «Yala completo» y «Solo grupos» (AJU-22, media)

- **En el iPhone:** Cambias de modo cuando quieras, sin borrar nada.
- **En la web:** Una cuenta de solo grupos lee que lo active en su iPhone.
- **Arreglo:** Permitir activar Yala completo desde la web con el alta que ya existe.
- **Código iPhone:** `Yala/App/Views/Settings/UsageModeSettingsView.swift:50`, `Yala/App/Views/Settings/UsageModeSettingsView.swift:59`, `Yala/App/Views/Settings/ReturnToFullYalaView.swift:89`
- **Código Web:** `webapp/src/client/i18n/es.ts:184`, `webapp/src/client/app/Configurar.tsx:352`

### Cerrar las sesiones web no pide confirmación (AJU-31, baja)

- **En el iPhone:** «Cerrar todas las sesiones web» pregunta antes.
- **En la web:** «Cerrar las demás sesiones web» las cierra al tocarlo.
- **Arreglo:** Pedir un segundo toque.
- **Código iPhone:** `Yala/App/Views/ConnectedBrowsers/ConnectedBrowsersView.swift:71`
- **Código Web:** `webapp/src/client/app/Configurar.tsx:343`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-859)

- **AJU-06:** «Eliminar mi cuenta» en Ajustes, con dos confirmaciones y el aviso de saldos pendientes en tus grupos. Vaciar datos queda en `tickets/backlog/2026-12-30-web-vaciar-datos.md`.
- **AJU-05:** la moneda principal se cambia con vista previa del saldo y confirmación; las secundarias, hasta dos. El iPhone no recalcula nada guardado al cambiar la principal: reconvierte cada registro con la tasa de su día, igual que la web.
- **AJU-22:** una cuenta solo de Grupos activa Yala completo con el alta de siempre. Antes avisa a quien ya lleva sus finanzas en un iPhone con iCloud.
- **AJU-31:** «Cerrar las demás sesiones web» pregunta antes.
- **Pruebas:** `webapp/test/paridad2-ajustes/` (Worker, textos y SQL) y `gateway/test/web.accountDelete.test.ts`.
- **Para que funcione en producción:** Dan aplica `webapp/supabase/web9_18_paridad_ajustes.sql`, despliega el gateway y después la web, en ese orden.
