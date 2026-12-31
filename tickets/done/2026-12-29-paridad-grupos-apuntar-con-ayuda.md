---
id: 2026-12-29-paridad-grupos-apuntar-con-ayuda
status: done
priority: medium
area: "web, app, groups"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Groups/GroupDetailView.swift
  - gateway/src/web/groupsWriter.ts
  - webapp/src/client/app/BandejaDetalle.tsx
  - webapp/src/client/app/GrupoEstadisticas.tsx
  - webapp/src/client/app/Grupos.tsx
  - webapp/src/worker/escrituraBandeja.ts
  - webapp/src/worker/ia.ts
  - webapp/src/worker/lecturas/grupoEstadisticas.ts
  - webapp/src/worker/lecturas/personas.ts
---
# Paridad app y web: Grupos: apuntar por voz, foto o chat

**Qué gana la persona.** Las formas rápidas del iPhone y los pagos programados del grupo.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-apuntar-con-ayuda`: ahí está cada diferencia con su captura.

## Arreglos

### Apuntar gastos de grupo por voz, foto o chat, y crear el grupo con ayuda de Yala (GRU-52, media)

- **En el iPhone:** Dictas, mandas una foto o le escribes a Yala, y arma el gasto o el grupo.
- **En la web:** Hoy, solo el formulario: la foto y la voz de «Dividir una boleta» están apagadas en producción. No hay chat ni asistente para crear el grupo.
- **Ejemplo, y prueba de cierre:** «Pagué 60 del taxi con Ana y Bruno»: en la app queda listo; en la web se escribe a mano.
- **Arreglo:** Llevar la captura de Nuevo registro de la web al gasto de grupo.
- **Código iPhone:** `Yala/App/Views/Groups/GroupsContainerView.swift:1594`, `Yala/App/Views/Groups/Captura/GroupVoiceCaptureView.swift:1`, `Yala/App/Views/Groups/Captura/GroupAIChatView.swift:1`, `Yala/App/Views/Groups/AsistenteGrupo/AsistenteGrupoView.swift:1`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:326`, `webapp/src/client/app/DividirBoleta.tsx:52`

### Pagos programados de un grupo (GRU-54, media)

- **En el iPhone:** Un pago programado puede ser de un grupo; al tocar la fecha abre el gasto de grupo ya lleno.
- **En la web:** Se ve en la Bandeja, pero se completa y se cambia solo en el iPhone.
- **Ejemplo, y prueba de cierre:** El alquiler de cada mes entre tres: en la web no puedes confirmarlo.
- **Arreglo:** Permitir aprobar el pendiente de grupo desde la Bandeja web.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxView.swift:421`, `Yala/App/Logic/GroupScheduledExpenseTemplateLogic.swift:1`
- **Código Web:** `webapp/src/client/app/PagoDetalle.tsx:11`, `webapp/src/worker/lecturas/bandeja.ts:73`, `webapp/src/worker/escrituraBandeja.ts:153`

### Cambiar gastos o pagos de un grupo archivado (GRU-29, baja)

- **En el iPhone:** Deja editar y borrar gastos, y confirmar o quitar pagos.
- **En la web:** Todo queda en solo lectura hasta desarchivar.
- **Ejemplo, y prueba de cierre:** Un gasto mal escrito en un viaje archivado: la web obliga a desarchivar primero.
- **Arreglo:** Decidir cuál es la regla. Lo más claro es que las dos lo bloqueen o las dos lo permitan.
- **Código iPhone:** `Yala/App/Views/Groups/GroupDetailView.swift:527`, `Yala/App/Views/Groups/GroupDetailView.swift:748`, `Yala/App/ViewModels/GroupDetailViewModel.swift:139`
- **Código Web:** `webapp/src/client/app/Grupos.tsx:997`, `gateway/src/web/groupsWriter.ts:211`

### El archivo exportado de grupos no es el mismo (GRU-44, baja)

- **En el iPhone:** Un archivo con todos tus grupos, del gasto más antiguo al más reciente.
- **En la web:** Un archivo por grupo, del más reciente al más antiguo.
- **Ejemplo, y prueba de cierre:** Con cuatro grupos, en la web son cuatro descargas y la primera fila es el último gasto.
- **Arreglo:** Ordenar de antiguo a reciente y añadir una descarga con todos los grupos.
- **Código iPhone:** `Yala/Utils/GroupsExportBuilder.swift:81`, `Yala/Utils/GroupsExportBuilder.swift:89`, `Yala/Utils/GroupsExportBuilder.swift:94`
- **Código Web:** `webapp/src/client/app/GrupoEstadisticas.tsx:95`, `webapp/src/worker/lecturas/grupoEstadisticas.ts:452`, `webapp/src/worker/groups.ts:534`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Avance

30-dic-2026 (YAL-880), en Yala web:

- **GRU-54, hecho:** el pendiente de un pago que se comparte se aprueba desde la Bandeja con «Apuntar en el grupo».
- **GRU-29, hecho:** la regla es la del iPhone. Un grupo archivado no admite nada nuevo, pero deja corregir y borrar gastos, y borrar y confirmar pagos. Necesita `webapp/supabase/web9_28_paridad_personas.sql`.
- **GRU-44, hecho:** el archivo va de antiguo a reciente y «Descargar todos los grupos» los junta en uno.

31-dic-2026 (YAL-936), en Yala web:

- **GRU-52, hecho.** El grupo tiene «Apuntar con Yala IA»: «Pagué 60 del taxi con Ana y Bruno», escrito o dictado, queda repartido entre los tres, a 20 cada uno, y se guarda con un toque. Un nombre que no está en el grupo se señala y pasa por la revisión. El chat de Yala IA deja marcadas a las personas nombradas. «Nuevo grupo» abre el asistente de seis pasos del iPhone, con «Usar formulario».

## Resolución

Las cuatro diferencias están cerradas en Yala web. Pruebas: `webapp/test/paridad3-grupos-ayuda/`. Capturas: `capturas/grupos-web-apuntar/`. Funciona cuando se despliegue Yala web; no necesita SQL ni cambios en el gateway.

Queda fuera del asistente «Traer de Splitwise o Tricount», que tiene su propio trabajo en la web.
