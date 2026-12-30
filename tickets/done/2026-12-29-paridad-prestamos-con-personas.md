---
id: 2026-12-29-paridad-prestamos-con-personas
status: done
priority: high
area: "web, app, scheduled-payments, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/Models/SplitSettlement.swift
  - Yala/Services/CloudSync/EntityEmissionMap.swift
  - gateway/src/web/groupsWriter.ts
  - qa/cloud/prestamos_2_4_loan_columns.sql
  - shared-core/src/logic/groups.ts
  - webapp/src/client/app/Personas.tsx
  - webapp/src/worker/groupsWrite.ts
  - webapp/src/worker/lecturas/personas.ts
---
# Paridad app y web: Préstamos con personas en la web

**Qué gana la persona.** Prestar no sale como gasto; se apunta, se abona una parte, se mueve la fecha y se recuerda.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-prestamos-con-personas`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### Un préstamo a una persona cuenta como gasto en la web (EST-04, alta)

- **En el iPhone:** «Le presté», «Me prestó» y sus devoluciones mueven el saldo, pero no son gasto ni ingreso.
- **En la web:** La web no sabe que ese pago es un préstamo y lo suma como gasto e ingreso.
- **Ejemplo, y prueba de cierre:** Prestas S/ 500 a Ana desde Personas: en la app el gasto del mes no cambia; en la web suben S/ 500 los gastos (y S/ 500 los ingresos, por la otra mitad en «Grupos»).
- **Arreglo:** La marca de préstamo vive solo en el teléfono: hay que subirla (qa/cloud/prestamos_2_4_loan_columns.sql) y pasarla al ajuste de grupos de shared-core, que ya la acepta.
- **Nota:** El propio código de la web lo declara. Necesita SQL y despliegue de Dan. Afecta también a la Comparativa y al Panel.
- **Código iPhone:** `Yala/App/Logic/Prestamos/PrestamosEnEstadisticas.swift:7-22`, `Yala/Models/SplitSettlement.swift:38-44`
- **Código Web:** `shared-core/src/logic/groups.ts:36-41`, `webapp/src/worker/lecturas/estadisticas.ts:134`

### No se puede apuntar un préstamo a una persona en la web (PAGO-15, alta)

- **En el iPhone:** «Le presté» y «Me prestó», con cuenta, fecha, para cuándo, aviso y nota.
- **En la web:** La web los muestra y dice «Los préstamos se apuntan en tu iPhone».
- **Arreglo:** Escritura del préstamo en la web, por la misma vía que «Saldar».
- **Nota:** Puede coincidir con el área de Personas.
- **Código iPhone:** `Yala/App/Views/Compartido/PrestamosHojas.swift:14`, `Yala/App/Views/Compartido/PrestamosFicha.swift:171`, `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift:272`, `Yala/App/Views/Compartido/PrestamosHojas.swift:115`, `Yala/App/Views/Compartido/PrestamosHojas.swift:217`, `Yala/App/Views/Compartido/PrestamosHojas.swift:280`
- **Código Web:** `webapp/src/client/app/Personas.tsx:177`, `webapp/src/client/i18n/areas/personas.ts:49`, `webapp/src/client/app/Personas.tsx:152`

### Abonar una parte, mover la fecha y recordarle a la persona solo se puede en la app (PAGO-16, media)

- **En el iPhone:** «Registrar abono» (todo o una parte, con cuenta), «Fecha para devolver» editable y «Recordarle» con imagen para compartir.
- **En la web:** Solo «Saldar» en el grupo; la fecha se ve, pero no se cambia.
- **Arreglo:** Añadir abono parcial, cambio de fecha y texto para copiar o compartir.
- **Código iPhone:** `Yala/App/Views/Compartido/PrestamosHojas.swift:115`, `Yala/App/Views/Compartido/PrestamosHojas.swift:217`, `Yala/App/Views/Compartido/PrestamosHojas.swift:309`, `Yala/App/Views/Compartido/PrestamosFicha.swift:137`
- **Código Web:** `webapp/src/client/app/Personas.tsx:126-149`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-857)

- **EST-04.** La marca y la fecha del préstamo suben del iPhone (manifest de Grupos v6) y la web aparta el préstamo, el abono que lo
  devuelve entero y el registro apuntado desde la Bandeja. Prestar S/ 500 ya no cambia los gastos ni los ingresos del mes, tampoco en
  el Panel, la Comparativa, los presupuestos y el Flujo de caja.
- **PAGO-15.** «Le presté» y «Me prestó» en la ficha de la persona, con cuenta, fecha, para cuándo y nota. El aviso del día acordado se
  enciende en el iPhone, que es quien lo da.
- **PAGO-16.** Abono (todo o una parte, con cuenta), fecha para devolver y «Recordarle» con texto para compartir o copiar.

Pruebas: `webapp/test/paridad2-prestamos-personas/` (con su SQL), `gateway/test/paridad2-prestamos-personas/` y
`YalaTests/Paridad2PrestamosPersonas/`. Falta desplegar: `webapp/supabase/web9_16_prestamos_personas.sql`, el gateway y la web.
