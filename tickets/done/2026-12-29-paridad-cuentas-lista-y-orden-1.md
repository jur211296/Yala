---
id: 2026-12-29-paridad-cuentas-lista-y-orden-1
status: done
priority: medium
area: "web, app, accounts, panel"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/ViewModels/Accounts/AccountFormViewModel.swift
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/app/Cuentas.tsx
  - webapp/src/client/i18n/areas/cuentas.ts
  - webapp/src/worker/escrituraCatalogos.ts
  - webapp/src/worker/lecturas/cuentas.ts
  - webapp/src/worker/lecturas/preferencias.ts
  - webapp/supabase/ (migración nueva)
---
# Paridad app y web: Cuentas: tu orden y tu dinero (1 de 2)

**Qué gana la persona.** El orden, el ícono y qué cuentas suman en «Tu dinero hoy» valen en los dos lados.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuentas-lista-y-orden-1`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### El orden que le das a tus cuentas no se respeta ni se puede cambiar en la web (CTA-23, media)

- **En el iPhone:** Se ordenan arrastrando y el orden se guarda en tu cuenta.
- **En la web:** Siempre por nombre y sin forma de cambiarlo.
- **Ejemplo, y prueba de cierre:** Orden en la app: Sueldo, Efectivo, Ahorros. En la web: Ahorros, Efectivo, Sueldo.
- **Arreglo:** Leer el orden guardado y añadir «Ordenar», como en Categorías.
- **Código iPhone:** `Yala/App/Views/Settings/AccountsSettingsListView.swift:269`, `Yala/App/Services/AppPreferences.swift:200`
- **Código Web:** `webapp/src/worker/lecturas/cuentas.ts:205`, `webapp/src/client/app/Cuentas.tsx:115`

### No se elige qué cuentas cuentan en «Tu dinero hoy» (PANEL-32, media)

- **En el iPhone:** Desde el «?» eliges qué cuentas suman en «Tu dinero hoy».
- **En la web:** Lista qué suma y qué no, y dice que se elige en tu iPhone.
- **Ejemplo, y prueba de cierre:** Quieres dejar fuera tu cuenta de ahorro: solo en el iPhone.
- **Arreglo:** Web: un interruptor por cuenta en esa hoja, guardado en la preferencia que ya sincroniza.
- **Código iPhone:** `Yala/App/Views/Panel/InfoSheets/PanelSaldoInfoSheet.swift:164`, `Yala/App/Views/Panel/InfoSheets/PanelSaldoInfoSheet.swift:196`, `Yala/App/Views/Accounts/AccountFormView.swift:1233`
- **Código Web:** `webapp/src/client/app/Cuentas.tsx:231`, `webapp/src/worker/lecturas/cuentas.ts:210`, `webapp/src/client/i18n/areas/cuentas.ts:111`

### El ícono que eliges en la web se pierde al guardar la cuenta en la app (CTA-34, baja)

- **En el iPhone:** No se elige: sale del tipo de cuenta, y se vuelve a poner cada vez que guardas.
- **En la web:** Se elige entre 12.
- **Ejemplo, y prueba de cierre:** Pones una alcancía en la web; editas el nombre en la app y el ícono vuelve al de su tipo.
- **Arreglo:** Que la app conserve el ícono si no cambia el tipo, o quitar el selector en la web.
- **Código iPhone:** `Yala/App/ViewModels/Accounts/AccountFormViewModel.swift:1449`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:766`, `webapp/src/client/app/formulario.tsx:21`

### La web no dice cuántas cuentas activas tienes ni cuánto suman (CTA-36, baja)

- **En el iPhone:** Arriba: «5 activas» y el total.
- **En la web:** La lista empieza sin total.
- **Arreglo:** Añadir la cabecera con el número y el total.
- **Nota:** El total de la web está en ¿Por qué este monto?, en el Panel.
- **Código iPhone:** `Yala/App/Views/Settings/CuentasAjustes24/CuentasCabecera24.swift:44`
- **Código Web:** `webapp/src/client/app/Cuentas.tsx:112`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-869)

- **CTA-23.** La lista, el Panel y la barra lateral siguen el orden guardado, y «Ordenar» lo cambia con flechas.
- **PANEL-32.** En «¿Por qué este monto?» hay un interruptor por cuenta para «Tu dinero hoy».
- **CTA-34.** La app conserva el ícono elegido en la web; solo lo cambia si cambia el tipo.
- **CTA-36.** Arriba de la lista: cuántas activas y cuánto suman, sin las excluidas ni las de tus grupos.

Necesita `webapp/supabase/web9_23_paridad_cuentas_orden_diseno.sql`. Sin ella, la web lee el orden, las cuentas elegidas y los diseños del iPhone, y al cambiarlos dice que todavía no está disponible.

Pruebas: `webapp/test/paridad3-cuentas/`. Capturas: `capturas/2026-12-30-paridad3-cuentas/`. Se ve cuando Dan despliegue la web.
