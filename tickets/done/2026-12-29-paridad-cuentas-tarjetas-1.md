---
id: 2026-12-29-paridad-cuentas-tarjetas-1
status: done
priority: medium
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/app/Cuentas.tsx
  - webapp/src/client/i18n/areas/cuentas.ts
  - webapp/src/worker/escrituraCatalogos.ts
  - webapp/src/worker/lecturas/cuentas.ts
---
# Paridad app y web: Tarjetas: varias monedas, corte y diseño (1 de 2)

**Qué gana la persona.** Añades otra moneda a una tarjeta, pones su corte y ves su diseño.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuentas-tarjetas-1`: ahí está cada diferencia con su captura.

## Arreglos

### No se puede añadir, vincular ni separar otra divisa de una tarjeta (CTA-22, media)

- **En el iPhone:** «Otras divisas»: añadir una línea, vincular una cuenta que ya existe, separarla o eliminarla. Al crear una tarjeta también lo ofrece.
- **En la web:** Se ven las líneas, pero no se crean ni se vinculan.
- **Ejemplo, y prueba de cierre:** Tarjeta en soles y dólares: en la web solo se puede crear en una de las dos monedas.
- **Arreglo:** Añadir «Otras divisas» al formulario de la tarjeta.
- **Código iPhone:** `Yala/App/ViewModels/Accounts/AccountFormViewModel+Lines.swift:145`, `Yala/App/ViewModels/Accounts/AccountFormViewModel+Lines.swift:166`, `Yala/App/ViewModels/Accounts/AccountFormViewModel+Lines.swift:192`, `Yala/App/Views/Accounts/AccountLineSheets.swift:339`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:763`

### Las cuentas que Yala crea para tus grupos salen mezcladas y con botones que fallan (CTA-25, media)

- **En el iPhone:** Van en la sección «Sistema», solo para ver.
- **En la web:** Salen entre las tuyas. «Editar» abre el formulario bloqueado, pero «Archivar» y «¿No cuadra con tu banco?» se ofrecen y responden con un error.
- **Ejemplo, y prueba de cierre:** Abrir «Grupos PEN» en la web y tocar Archivar dos veces: la nube lo rechaza.
- **Arreglo:** Marcar las cuentas de sistema en la lectura, ponerlas en «Sistema» y quitarles esas acciones.
- **Código iPhone:** `Yala/App/ViewModels/AccountsSettingsListViewModel.swift:67`, `Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift:165`
- **Código Web:** `webapp/src/worker/lecturas/cuentas.ts:178`, `webapp/src/client/app/CuentaDetalle.tsx:432`, `webapp/supabase/web6_01_escritura_personal.sql:775`, `webapp/src/worker/conciliador.ts:164`

### Archivar o renombrar una tarjeta con varias divisas deja sus líneas como estaban (CTA-26, media)

- **En el iPhone:** Al archivar pregunta si archivar también las líneas; al renombrar, las líneas cambian de nombre.
- **En la web:** Archiva o renombra solo la principal, sin preguntar.
- **Ejemplo, y prueba de cierre:** Tarjeta Visa en soles con una línea en dólares: archivada desde la web, la línea en dólares sigue activa.
- **Arreglo:** Preguntar por las líneas al archivar y renombrarlas con la tarjeta.
- **Código iPhone:** `Yala/App/ViewModels/Accounts/AccountFormViewModel+Lines.swift:208`, `Yala/App/ViewModels/Accounts/AccountFormViewModel+Lines.swift:220`
- **Código Web:** `webapp/src/worker/escrituraCatalogos.ts:354`, `webapp/src/client/app/CuentaDetalle.tsx:800`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-869)

- **CTA-22.** Al editar una tarjeta está «Otras divisas»: añadir una línea, vincular una cuenta que ya existe (con el motivo de las que no se pueden) y desvincularla. Al crear una tarjeta también se ofrece. Una línea no cuenta para el plan gratis; desvincularla sí.
- **CTA-25.** Las cuentas de tus grupos van en «Sistema», solo para ver: sin «Editar», «Archivar» ni «¿No cuadra con tu banco?».
- **CTA-26.** Archivar una tarjeta con líneas pregunta si archivarlas también. Renombrarla renombra sus líneas; una con nombre propio se queda.

Pruebas: `webapp/test/paridad3-cuentas/`. Capturas: `capturas/2026-12-30-paridad3-cuentas/`. Se ve cuando Dan despliegue la web.
