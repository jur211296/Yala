---
id: 2026-12-29-paridad-solo-gastos-en-toda-la-web-2
status: done
priority: high
area: "web, app, accounts, inbox, panel, records, scheduled-payments, settings"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Panel/FXPnLCard.swift
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/Bandeja.tsx
  - webapp/src/client/app/BandejaDetalle.tsx
  - webapp/src/client/app/Configurar.tsx
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/app/Cuentas.tsx
  - webapp/src/client/app/Favoritos.tsx
  - webapp/src/client/app/Pagos.tsx
  - webapp/src/client/app/ajustes/Listas.tsx
  - webapp/src/client/app/apuntar/CapturaIA.tsx
  - webapp/src/worker/lecturas/cuentas.ts
  - webapp/src/worker/lecturas/pagos.ts
---
# Paridad app y web: «Solo gastos» vale en toda la web (2 de 2)

**Qué gana la persona.** Con «Solo gastos», el Panel, la nota, las cuentas, los pagos y el formulario enseñan solo lo gastado, como en el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-solo-gastos-en-toda-la-web-2`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- «Solo gastos» y la tarjeta de saldo del Panel Recomendación: ocultarla en los dos: es una cifra de saldo.

## Arreglos

### «Solo gastos» no cambia nada en Cuentas de la web (CTA-24, alta)

- **En el iPhone:** Sin saldos: cada cuenta enseña lo gastado, no se pide saldo al crear y se ocultan el estado de cuenta y «Así se forma tu saldo».
- **En la web:** Enseña saldos, «Por pagar», la curva y el estado de cuenta, y pide saldo inicial.
- **Ejemplo, y prueba de cierre:** Cuenta con S/ 2,000 y S/ 300 gastados en el mes: app, Gastado S/ 300; web, Saldo S/ 2,000.
- **Arreglo:** Aplicar la preferencia «Solo gastos» en la lista, el detalle y el formulario.
- **Nota:** El Panel, Registros y Estadísticas de la web sí la aplican.
- **Código iPhone:** `Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift:223`, `Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift:407`, `Yala/App/Views/Accounts/AsistenteCuenta/AsistenteCuentaLogica.swift:43`
- **Código Web:** `webapp/src/client/app/Cuentas.tsx:32`, `webapp/src/client/app/CuentaDetalle.tsx:332`, `webapp/src/client/app/CuentaDetalle.tsx:461`

### «Solo gastos» no quita los ingresos de Planificados en la web (PAGO-40, media)

- **En el iPhone:** Con «Solo gastos» los ingresos planificados no se ven.
- **En la web:** Siguen en la lista, en «Por cobrar» y en el filtro «Ingresos».
- **Ejemplo, y prueba de cierre:** Sueldo planificado de S/ 5,000 con «Solo gastos» encendido: la app no lo muestra; la web sí.
- **Arreglo:** Leer la preferencia en la lectura de pagos y ocultar ingresos y su filtro.
- **Código iPhone:** `Yala/App/ViewModels/ScheduledPaymentsViewModel.swift:552-554`
- **Código Web:** `webapp/src/worker/lecturas/pagos.ts:200-300`, `webapp/src/client/app/Pagos.tsx:43-48`

### Con «Solo gastos» activado, la web sigue ofreciendo Ingreso y Transferencia (NUEVO-23, media)

- **En el iPhone:** Solo se registran gastos, y los favoritos de ingreso y transferencia no aparecen.
- **En la web:** El selector y los favoritos muestran los tres tipos, aunque el resto de la web sí respeta el modo.
- **Ejemplo, y prueba de cierre:** Activas «Solo gastos» y registras un ingreso en la web: se guarda, pero Registros no lo muestra porque filtra solo gastos.
- **Arreglo:** Leer la preferencia en Nuevo registro, Favoritos y captura con IA y ofrecer solo Gasto.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:874-876`, `Yala/App/Views/Transactions/NewTransactionView.swift:940`, `Yala/App/Logic/FavoritesVisibility.swift:10-24`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:529-545`, `webapp/src/client/app/Favoritos.tsx:568-573`, `webapp/src/client/app/Registros.tsx:288`

### En «Solo gastos» la tarjeta sale en el iPhone y no en la web (PANEL-30, baja)

- **En el iPhone:** La tarjeta se enseña también en «Solo gastos».
- **En la web:** En «Solo gastos» no sale.
- **Ejemplo, y prueba de cierre:** Con 1,000 dólares y «Solo gastos» encendido, solo el iPhone enseña la ganancia.
- **Arreglo:** Decidir una regla. Ocultarla en la app parece lo coherente: es una cifra de saldo.
- **Nota:** En la app no hay ninguna condición de «Solo gastos» en la tarjeta ni donde se pone.
- **Código iPhone:** `Yala/App/Views/Panel/PanelView.swift:932`, `Yala/App/Views/Panel/FXPnLCard.swift:33`
- **Código Web:** `webapp/src/client/app/Panel.tsx:309`

### Con «Solo gastos», la web no atenúa las categorías de ingreso (CTA-62, baja)

- **En el iPhone:** Salen atenuadas y con «(oculta)».
- **En la web:** Salen como las demás.
- **Arreglo:** Atenuarlas igual.
- **Código iPhone:** `Yala/App/Views/Settings/CategoriesSettingsListView.swift:287`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:217`

### Con «Solo gastos», la web sigue pidiendo Gasto o Ingreso (BAN-32, baja)

- **En el iPhone:** Oculta el tipo y el signo del monto.
- **En la web:** Enseña el selector y el signo siempre.
- **Arreglo:** En la web: ocultar tipo y signo si la preferencia está puesta.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:458`, `Yala/App/Views/Inbox/InboxDraftRowView.swift:341`
- **Código Web:** `webapp/src/client/app/BandejaDetalle.tsx:421`, `webapp/src/client/app/preferencias.ts:217`

### «Solo gastos» se activa sin avisar (AJU-30, baja)

- **En el iPhone:** Está en «Cómo usas Yala» y pide confirmación, porque oculta ingresos, transferencias y saldos.
- **En la web:** Es un interruptor de Personalización y cambia al instante, también en el iPhone.
- **Arreglo:** Añadir la misma confirmación o, al menos, la explicación debajo.
- **Código iPhone:** `Yala/App/Views/Settings/UsageModeSettingsView.swift:88`, `Yala/App/Views/Settings/UsageModeSettingsView.swift:178`
- **Código Web:** `webapp/src/client/app/Configurar.tsx:405`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-29 (YAL-831). Pruebas en `webapp/test/paridad-solo-gastos/` y `YalaTests/ParidadSoloGastos/`.

- **CTA-24** La lista y el detalle de una cuenta enseñan lo gastado en el período: S/ 300, no S/ 2,000. Sin estado de cuenta ni «Así se forma tu saldo», y «Nueva cuenta» no pide saldo. «Últimos registros» enseña solo gastos.
- **PAGO-40** El servidor lee la preferencia y no manda los ingresos: el sueldo de S/ 5,000 no sale en la lista, en «Por cobrar» ni como filtro. «Nuevo pago» no ofrece Ingreso.
- **NUEVO-23** Nuevo registro, Favoritos y la captura con IA solo registran gastos.
- **PANEL-30** Se cambió el iPhone, por decisión de Jürgen: la tarjeta de tipo de cambio no sale con «Solo gastos».
- **CTA-62** Las categorías de ingreso salen atenuadas y con «(oculta)».
- **BAN-32** La Bandeja no pide el tipo y un gasto va sin signo. Un ingreso que ya llegó sigue siendo ingreso, con su «+»; el iPhone todavía lo pasa a gasto (YAL-843).
- **AJU-30** Ajustes explica qué oculta y pide confirmación al encender y al apagar.
