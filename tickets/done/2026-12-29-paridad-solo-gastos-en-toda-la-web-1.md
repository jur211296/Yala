---
id: 2026-12-29-paridad-solo-gastos-en-toda-la-web-1
status: done
priority: high
area: "web, panel"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Panel.tsx
  - webapp/src/worker/data.ts
  - webapp/src/worker/lecturas/cuentas.ts
  - webapp/src/worker/lecturas/saludFinanciera.ts
---
# Paridad app y web: «Solo gastos» vale en toda la web (1 de 2)

**Qué gana la persona.** Con «Solo gastos», el Panel, la nota, las cuentas, los pagos y el formulario enseñan solo lo gastado, como en el iPhone.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-solo-gastos-en-toda-la-web-1`: ahí está cada diferencia con su captura.

**Relacionado.** `tickets/done/2026-12-28-web-salud-financiera-ignora-solo-gastos.md` describe el mismo fallo de la nota: al hacer este lote se cierran las dos.

## Arreglos

### La nota no se entera de «Solo gastos» (PANEL-04, alta)

- **En el iPhone:** En «Solo gastos», «Lo que te queda» no cuenta y las otras partes se reparten su peso.
- **En la web:** Sigue contando «Lo que te queda» y habla de tus ingresos, aunque tengas «Solo gastos» encendido.
- **Ejemplo, y prueba de cierre:** Presupuestos 100, Ritmo 100, Compromisos 60 y Lo que te queda 30: el iPhone da 86; la web, 75.
- **Arreglo:** Web: pedir también esa preferencia al calcular la nota.
- **Nota:** Ticket del 28-dic: sigue abierto.
- **Código iPhone:** `Yala/App/ViewModels/PanelViewModel.swift:3978`, `Yala/App/Logic/Calculators/FinancialScoreCalculator.swift:309`, `Yala/App/Logic/Calculators/FinancialScoreCalculator.swift:105`, `Yala/App/Logic/Calculators/FinancialScoreCalculator.swift:100`
- **Código Web:** `shared-core/src/toolCore.ts:90`, `webapp/src/worker/lecturas/saludFinanciera.ts:343`, `webapp/src/worker/lecturas/registros.ts:47`

### En «Solo gastos», la cifra grande no sigue el período (PANEL-09, alta)

- **En el iPhone:** El gasto del período elegido, con la variación contra el período anterior.
- **En la web:** Siempre el gasto del mes en curso, sin variación.
- **Ejemplo, y prueba de cierre:** Con «Mes pasado» y 2,400 gastados en noviembre: el iPhone dice 2,400; la web enseña los de diciembre.
- **Arreglo:** Web: usar el gasto del período elegido, con su rótulo y su variación.
- **Código iPhone:** `Yala/App/Views/Panel/HeroMonthView.swift:295`, `Yala/App/Views/Panel/HeroMonthView.swift:307`
- **Código Web:** `webapp/src/client/app/Panel.tsx:218`, `webapp/src/client/app/Panel.tsx:229`

### En «Solo gastos», las tarjetas de cuentas enseñan otra cifra (PANEL-10, alta)

- **En el iPhone:** Cada cuenta enseña lo gastado en el período.
- **En la web:** Cada cuenta enseña su saldo.
- **Ejemplo, y prueba de cierre:** BCP con saldo 1,200 y 450 gastados este mes: el iPhone dice 450; la web, 1,200.
- **Arreglo:** Web: enseñar lo gastado por cuenta en el período cuando «Solo gastos» está encendido.
- **Nota:** La barra lateral de cuentas de la web tampoco cambia.
- **Código iPhone:** `Yala/App/ViewModels/PanelViewModel.swift:1492`, `Yala/App/Views/Panel/AccountsCarouselView.swift:231`
- **Código Web:** `webapp/src/client/app/Panel.tsx:119`, `webapp/src/client/app/Panel.tsx:146`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-29 (YAL-827). Pruebas en `webapp/test/paridad-panel/`.

- **PANEL-04** La nota lee «Solo gastos» y deja fuera «Lo que te queda»: 86, no 75. Cierra también `tickets/done/2026-12-28-web-salud-financiera-ignora-solo-gastos.md`.
- **PANEL-09** La cifra grande es el gasto del período elegido, con cuánto cambió: 2,400 en «Mes pasado».
- **PANEL-10** Cada cuenta enseña lo gastado en el período, también en la barra lateral: S/ 450, no S/ 1,200.
