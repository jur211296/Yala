---
id: 2026-12-29-paridad-presupuestos-limite-por-regla
status: done
priority: high
area: "web, budgets, inbox"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - shared-core/src/logic/
  - shared-core/src/logic/budgets.ts
  - webapp/src/client/app/PresupuestoDetalle.tsx
  - webapp/src/client/app/Presupuestos.tsx
  - webapp/src/worker/escrituraPlanificacion.ts
  - webapp/src/worker/ia.ts
  - webapp/src/worker/lecturas/presupuestos.ts
  - webapp/src/worker/lecturas/saludFinanciera.ts
  - webapp/test/ia/
---
# Paridad app y web: Presupuestos: el límite según lo que ganas o gastas

**Qué gana la persona.** La web calcula el mismo límite que el iPhone, y se puede poner, cambiar y quitar.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-presupuestos-limite-por-regla`: ahí está cada diferencia con su captura.

## Arreglos

### El límite «según lo que ganas» o «según lo que gastas» no se calcula en la web (PRE-04, alta)

- **En el iPhone:** El límite se calcula solo cada mes: un porcentaje de lo que te entró, o lo que sueles gastar. Los meses anteriores llevan el suyo.
- **En la web:** Usa el monto escrito a mano. El detalle avisa en una nota; la lista y el Panel, no.
- **Ejemplo, y prueba de cierre:** 20 % de S/ 5,250 cobrados = S/ 1,050, monto escrito S/ 800, gastado S/ 900: la app dice «Te quedan S/ 150»; la web, «Te pasaste por S/ 100».
- **Arreglo:** Portar el cálculo del límite por regla al servidor de la web (o al núcleo) y usarlo en lista, detalle, historial y Panel.
- **Nota:** Mientras tanto, al menos avisarlo en la lista y en el Panel.
- **Código iPhone:** `Yala/App/Logic/LimiteDelPresupuesto/LimiteDelPresupuesto.swift:150`, `Yala/App/Logic/LimiteDelPresupuesto/LimiteDelPresupuesto.swift:199`, `Yala/App/Logic/LimiteDelPresupuesto/LimiteDelPresupuestoResolver.swift:25`, `Yala/App/ViewModels/BudgetsViewModel.swift:523`, `Yala/App/ViewModels/PanelViewModel.swift:3148`
- **Código Web:** `shared-core/src/logic/budgets.ts:139`, `webapp/src/worker/lecturas/presupuestos.ts:77`, `webapp/src/worker/lecturas/presupuestos.ts:391`, `webapp/src/client/app/PresupuestoDetalle.tsx:521`, `webapp/src/worker/lecturas/saludFinanciera.ts:192`, `webapp/src/worker/lecturas/presupuestos.ts:18`, `webapp/src/client/app/SaludFinanciera.tsx:325`

### No se puede poner, cambiar ni quitar la regla del límite en la web, y cambiar el límite ahí no surte efecto en la app (PRE-05, alta)

- **En el iPhone:** Al crear o editar eliges «Monto fijo», «Según lo que ganas» (con porcentaje) o «Según lo que gastas».
- **En la web:** Solo hay un monto. Si el presupuesto tiene una regla, la web guarda el monto nuevo pero la regla sigue, y la app no cambia su límite.
- **Ejemplo, y prueba de cierre:** Presupuesto al 20 % de lo que ganas (S/ 1,050). En la web lo editas a S/ 1,300: la web enseña S/ 1,300 y la app sigue en S/ 1,050.
- **Arreglo:** Web: añadir la elección de regla y su porcentaje, y guardarla; como mínimo, avisar al editar.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetEditorView.swift:328`, `Yala/App/Views/Planning/BudgetEditorView.swift:1183`, `Yala/App/ViewModels/BudgetEditorViewModel.swift:307`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:792`, `webapp/src/worker/escrituraPlanificacion.ts:220`

### La propuesta de límite no es la misma en la app y en la web (BAN-06, alta)

- **En el iPhone:** Calcula lo típico con hasta 6 meses completos y solo quita un mes si es 3 veces lo normal o más.
- **En la web:** Para presupuestos nuevos mira 3 meses en vez de 6. Al ajustar uno, quita un mes en cuanto pasa del doble de lo normal (la app, desde el triple). Revisa como mucho 8 presupuestos.
- **Ejemplo, y prueba de cierre:** Presupuesto de S/ 800 con S/ 400, 420 y 1,000 gastados en los tres últimos meses: la app propone S/ 650 y la web, S/ 450. Uno nuevo con 100, 100, 100, 300, 300 y 300: la app propone S/ 200 y la web, S/ 300.
- **Arreglo:** En la web: usar 6 meses y el corte de 3 veces la mediana (desde 3 meses con gasto).
- **Nota:** Cuenta hecha a mano con las dos fórmulas; no se ejecutó.
- **Código iPhone:** `Yala/App/Logic/FlujoProyeccionInteligente/FlujoProyeccionInteligente.swift:51`, `Yala/App/Logic/PresupuestosIA/HistoriaDelPresupuesto.swift:15`, `Yala/App/Logic/PresupuestosIA/PresupuestosIACandidatas.swift:69`, `Yala/App/Logic/PresupuestosIA/PrediccionDelPresupuesto.swift:87`, `Yala/App/Logic/FlujoProyeccionInteligente/FlujoProyeccionInteligente.swift:399`, `Yala/App/Logic/PresupuestosIA/AvisosInteligentesReglas.swift:123`
- **Código Web:** `webapp/src/worker/ia.ts:1695`, `webapp/src/worker/ia.ts:1653`, `webapp/src/worker/ia.ts:1655`, `webapp/src/worker/ia.ts:1702`, `webapp/src/worker/ia.ts:1713`

### El detalle de un presupuesto no propone un límite mejor en la web (PRE-17, media)

- **En el iPhone:** Sale una tarjeta «Te propongo S/ X» con «Usar S/ X» y «Ahora no»; sin Pro, «Ajusta el límite a lo real». Los meses pasados no cambian al usarla.
- **En la web:** No hay propuesta en el detalle; está en la lista, bajo «Ver sugerencias».
- **Arreglo:** Web: enseñar en el detalle la sugerencia de ese presupuesto.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetDetailView.swift:73`, `Yala/App/Views/Planning/PresupuestosIA/SugerenciaPresupuestoTarjeta.swift:171`, `Yala/App/Views/Planning/PresupuestosIA/SugerenciaPresupuestoTarjeta.swift:189`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:402`, `webapp/src/client/app/panel/InsightsIA.tsx:255`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-29 (YAL-826). Pruebas en `webapp/test/paridad-presupuestos/`.

- **PRE-04** El límite por regla se calcula en el servidor de la web, mes a mes, con los mismos casos que las pruebas de la app. Lo usan la lista, el Panel, el detalle con su historial y la salud financiera. 20 % de S/ 5,250 con S/ 900 gastados: «Te quedan S/ 150».
- **PRE-05** El formulario pone, cambia y quita la regla y su porcentaje (1 a 100). Se guarda como la guarda la app. Con otro período, la regla se quita.
- **BAN-06** Hasta 6 meses completos y el corte en 3 veces la mediana: S/ 650 y S/ 200 en los dos ejemplos. Ya no hay tope de 8 presupuestos.
- **PRE-17** El detalle propone el límite: con Pro, «Te propongo S/ X» con «Usar» y «Ahora no»; sin Pro, «Ajusta el límite a lo real». No sale si el presupuesto sigue una regla.
