---
id: 2026-12-29-paridad-presupuestos-asistente
status: done
priority: medium
area: "web, budgets"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/PresupuestoDetalle.tsx
  - webapp/src/client/app/Presupuestos.tsx
  - webapp/src/client/app/panel/InsightsIA.tsx
  - webapp/src/worker/ia.ts
---
# Paridad app y web: Presupuestos: asistente y propuestas

**Qué gana la persona.** Crear paso a paso y aplicar o descartar propuestas juntas.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-presupuestos-asistente`: ahí está cada diferencia con su captura.

## Arreglos

### La web no tiene el asistente guiado para crear un presupuesto (PRE-11, media)

- **En el iPhone:** Pregunta paso a paso: qué cuenta, categorías con lo que llevas gastado, período, tope con «El mes pasado gastaste S/ X en esto» y opciones «Lo mismo», «10 % menos», «20 % menos», nombre sugerido, avisos y resumen. Se puede pasar al formulario.
- **En la web:** Se abre directamente un formulario vacío, sin pistas de lo que sueles gastar.
- **Arreglo:** Web: asistente equivalente o, como mínimo, lo gastado el período anterior y los tres atajos junto al límite.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetsListView.swift:445`, `Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift:160`, `Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift:258`, `Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift:210`
- **Código Web:** `webapp/src/client/app/Presupuestos.tsx:112`, `webapp/src/client/app/PresupuestoDetalle.tsx:713`

### «Presupuestos para ti» se usa distinto: en la web hay que pedirlo y se crea uno por uno (PRE-16, media)

- **En el iPhone:** La propuesta ya sale en la lista. Al abrirla marcas las que quieras y un botón las crea y ajusta juntas; se puede descartar.
- **En la web:** Hay que pulsar «Ver sugerencias»; cada una tiene su botón y no se pueden descartar.
- **Arreglo:** Web: enseñar la propuesta sin pedirla, con casillas, un botón común y «Ahora no».
- **Código iPhone:** `Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift:29`, `Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift:76`, `Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift:304`, `Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift:380`, `Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift:77`, `Yala/App/Views/Planning/PresupuestosIA/PresupuestosParaTiView.swift:384`, `Yala/App/Views/Planning/PresupuestosIA/SugerenciaPresupuestoTarjeta.swift:14`
- **Código Web:** `webapp/src/client/app/panel/InsightsIA.tsx:80`, `webapp/src/client/app/panel/InsightsIA.tsx:255`, `webapp/src/client/app/panel/InsightsIA.tsx:317`

### El aviso de la mascota sale en otro momento y en otro sitio (PRE-18, media)

- **En el iPhone:** Sale en la lista, desde el 90 % o al pasarte, una vez por período, con «Ajustar» y «Dejar así» en los dos casos.
- **En la web:** Sale solo dentro del detalle, desde el 75 % y cada vez que lo abres; cerca del límite no tiene botones.
- **Ejemplo, y prueba de cierre:** Presupuesto al 78 %: la web avisa siempre que lo abres; la app no dice nada hasta el 90 %.
- **Arreglo:** Web: avisar desde el 90 %, una vez por período y con los dos botones; valorar llevarlo a la lista.
- **Nota:** La pregunta también cambia: la app dice «¿Lo ajustamos o lo dejas así este mes?» y la web no nombra el período.
- **Código iPhone:** `Yala/App/Logic/MascotaPresupuestos/MascotaPresupuestoAvisoLogic.swift:42`, `Yala/App/Views/Planning/BudgetsListView.swift:97`, `Yala/App/Views/Planning/MascotaPresupuestos/MascotaPresupuestoAvisoTarjeta.swift:49`, `Yala/App/Views/Planning/MascotaPresupuestos/MascotaPresupuestoAvisoTarjeta.swift:86`
- **Código Web:** `webapp/src/client/app/PresupuestoDetalle.tsx:406`, `webapp/src/client/app/PresupuestoDetalle.tsx:416`

### La moneda del presupuesto se elige en la web y en la app no (PRE-22, media)

- **En el iPhone:** La moneda sale sola: la de la cuenta elegida si es una, o tu moneda principal.
- **En la web:** Hay un selector con todas. Por defecto trae la del primer presupuesto o, sin ninguno, soles, no tu moneda principal.
- **Ejemplo, y prueba de cierre:** Moneda principal euros y ningún presupuesto: la app lo crea en euros; la web propone soles.
- **Arreglo:** Web: proponer la moneda principal o la de la cuenta. App: decidir si ofrece el selector.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetEditorView.swift:1154`, `Yala/App/Views/Planning/BudgetEditorView.swift:1166`
- **Código Web:** `webapp/src/client/app/Presupuestos.tsx:114`, `webapp/src/client/app/PresupuestoDetalle.tsx:795`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-870)

«Nuevo presupuesto» abre el asistente de la app: qué quieres controlar, categorías, período, límite (con lo que gastaste el período anterior y tres atajos), nombre, avisos y resumen; «Usar formulario» lleva al de siempre. «Presupuestos para ti» sale sin pedirla, con casillas, un botón común («Ajustar 2») y «Ahora no», que la guarda hasta el día 1 del mes siguiente. La mascota avisa en la lista y en el detalle desde el 90 %, una vez por período, con «Ajustar» y «Dejar así». La moneda propuesta es la principal o la de la única cuenta elegida.

- Pantallas: `presupuestos/{Asistente,ParaTi,Gota}.tsx`. Servidor: `lecturas/presupuestosAsistente.ts`.
- «Ahora no» y «Dejar así» se recuerdan en este navegador, igual que en la app se recuerdan en el iPhone.
- En la app no cambia nada: si debe ofrecer elegir la moneda queda por decidir (PRE-22).

Pruebas: `webapp/test/paridad3-presupuestos/`. Capturas: `capturas/2026-12-30-paridad3-presupuestos/`. Se ve cuando Dan aplique la migración y despliegue la web.
