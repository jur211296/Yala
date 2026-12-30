---
id: 2026-12-29-paridad-presupuestos-crear-1
status: done
priority: high
area: "web, budgets"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/PresupuestoDetalle.tsx
  - webapp/src/client/app/Presupuestos.tsx
  - webapp/src/client/app/ajustes/CorreoYAlertas.tsx
  - webapp/src/worker/escrituraPlanificacion.ts
---
# Paridad app y web: Presupuestos: crear con alertas (1 de 2)

**Qué gana la persona.** Un presupuesto creado en la web avisa, y explica qué cuenta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-presupuestos-crear-1`: ahí está cada diferencia con su captura.

## Arreglos

### Un presupuesto creado en la web nunca avisa, y ahí no se pueden activar las alertas (PRE-07, alta)

- **En el iPhone:** Al crear, el asistente propone avisarte al 75 % y al 100 %. Al editar activas «Alertas» y eliges 50, 75, 90, 100 % u otros.
- **En la web:** No hay nada de alertas en el formulario ni en el detalle. Los que se crean ahí nacen con las alertas apagadas.
- **Ejemplo, y prueba de cierre:** Creas «Comida» de S/ 1,000 en los dos y gastas S/ 760: con el de la app llega el aviso del 75 %; con el de la web, ninguno.
- **Arreglo:** Web: activar 75 % y 100 % al crear, y añadir «Alertas» con sus porcentajes al formulario y al detalle.
- **Nota:** El vacío de la web promete «Con un presupuesto te aviso antes de que te pases». El aviso lo enseña el iPhone; lo que falta es configurarlo.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetEditorView.swift:693`, `Yala/App/Views/Planning/BudgetEditorView.swift:697`, `Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoEstado.swift:42`, `Yala/App/Views/Planning/BudgetDetailView.swift:381`
- **Código Web:** `webapp/src/worker/escrituraPlanificacion.ts:275`, `webapp/src/client/app/PresupuestoDetalle.tsx:851`, `webapp/src/client/i18n/areas/mascota.ts:19`

### Los avisos inteligentes de presupuesto no se pueden activar en la web (PRE-08, baja)

- **En el iPhone:** Ajustes › Notificaciones tiene «Avisos inteligentes»: a punto de pasarte, ritmo alto y buena racha.
- **En la web:** Correo y alertas no tiene nada de presupuestos.
- **Arreglo:** Web: enseñar el interruptor, o decir que se cambia en el iPhone.
- **Nota:** Vive en el almacén del iPhone: habría que llevarlo antes a la nube.
- **Código iPhone:** `Yala/App/Views/Settings/NotificationsSettingsView.swift:206`, `Yala/App/Logic/PresupuestosIA/AvisosInteligentesReglas.swift:105`
- **Código Web:** `webapp/src/client/app/ajustes/CorreoYAlertas.tsx:486`

### La web no avisa que un presupuesto cuenta todos los gastos (PRE-24, baja)

- **En el iPhone:** Fila y detalle dicen «Cuenta todos tus gastos» si no tiene filtros.
- **En la web:** No lo dice en la lista; en el detalle hay que leer la sección «¿Qué gastos cuenta?».
- **Arreglo:** Web: añadir la misma línea.
- **Código iPhone:** `Yala/App/Views/Planning/BudgetDetailView.swift:251`, `Yala/App/Views/Planning/BudgetRowView.swift:119`, `Yala/Resources/es.lproj/Localizable.strings:7347`
- **Código Web:** `webapp/src/client/app/Presupuestos.tsx:41`, `webapp/src/client/app/PresupuestoDetalle.tsx:609`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-870)

Un presupuesto creado en la web nace con alertas al 75 % y al 100 %, y crearlo enciende el interruptor general «Alertas de presupuesto». El formulario tiene el campo «Alertas» con 50, 75, 90, 100 % y uno propio. En Ajustes › Notificaciones está el interruptor general, y se dice que los avisos inteligentes se cambian en el iPhone. «Cuenta todos tus gastos» sale en la fila y en el detalle.

El aviso lo manda el iPhone: que llegue el del 75 % se comprobó hasta los datos que la app lee, no en un teléfono.

Necesita `webapp/supabase/web9_22_paridad_presupuestos.sql`. Sin ella, el presupuesto se crea igual y la web dice que enciendas las alertas en el iPhone.

Pruebas: `webapp/test/paridad3-presupuestos/`. Capturas: `capturas/2026-12-30-paridad3-presupuestos/`. Se ve cuando Dan aplique la migración y despliegue la web.
