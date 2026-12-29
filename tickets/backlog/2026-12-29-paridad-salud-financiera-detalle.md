---
id: 2026-12-29-paridad-salud-financiera-detalle
status: backlog
priority: medium
area: "web, panel"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Divisas.tsx
  - webapp/src/client/app/Panel.tsx
  - webapp/src/client/app/SaludFinanciera.tsx
  - webapp/src/client/app/navegacion.ts
  - webapp/src/client/i18n/areas/salud-financiera.ts
  - webapp/src/worker/data.ts
  - webapp/src/worker/lecturas/saludFinanciera.ts
---
# Paridad app y web: Salud financiera: tocar y mejorar

**Qué gana la persona.** Cada parte se abre y propone cómo subir la nota.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-salud-financiera-detalle`: ahí está cada diferencia con su captura.

## Arreglos

### En el detalle de la nota de la web no se puede tocar nada (PANEL-27, media)

- **En el iPhone:** Las partes de arriba te bajan a su sección; abres cada presupuesto, pago o cuenta, y hay botones para crear un presupuesto, ajustar un límite, ver en Registros, revisar pagos, agregar uno y registrar.
- **En la web:** Solo texto, barras y «¿Cómo se calcula?». Para actuar hay que cerrar e ir a la pantalla a mano.
- **Ejemplo, y prueba de cierre:** Te pasaste en Comida: el iPhone ofrece «Ajustar límite» y «Ver en Registros»; la web solo dice cuánto.
- **Arreglo:** Web: enlazar cada fila y añadir los botones a las pantallas que ya existen.
- **Código iPhone:** `Yala/App/Views/Panel/Sheets/FinancialScoreDetailSheet.swift:131`, `Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleView.swift:227`, `Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleView.swift:445`
- **Código Web:** `webapp/src/client/app/SaludFinanciera.tsx:360`, `webapp/src/client/app/SaludFinanciera.tsx:270`

### Faltan los consejos para mejorar la nota (PANEL-28, media)

- **En el iPhone:** Sugiere un límite más real, dónde recortar, por qué categoría empezar, cobros que se repiten, ingresos que esperas, cuentas en negativo, tu lista de pagos pendientes y tu resumen con IA.
- **En la web:** Un consejo arriba, lo vencido y el próximo pago; nada de lo demás.
- **Ejemplo, y prueba de cierre:** Comida se pasó en 3 de los últimos 4 períodos: el iPhone propone un límite nuevo; la web no.
- **Arreglo:** Web: portar las sugerencias al cálculo del servidor y enseñarlas en cada parte.
- **Nota:** El resumen con IA pide Yala Pro.
- **Código iPhone:** `Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleView.swift:560`, `Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleView.swift:722`, `Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleCargador.swift:195`
- **Código Web:** `webapp/src/client/app/SaludFinanciera.tsx:405`, `webapp/src/worker/lecturas/saludFinanciera.ts:321`

### La web no enseña los avisos del Panel (PANEL-34, media)

- **En el iPhone:** Avisa de registros sin cuenta, una oferta de Yala Pro o que llevas días sin registrar, y ofrece la guía del Panel.
- **En la web:** Solo avisos de cálculo, al pie.
- **Ejemplo, y prueba de cierre:** Borras una cuenta con registros: el iPhone avisa de que quedaron sin cuenta; la web no.
- **Arreglo:** Web: empezar por los registros sin cuenta. Ofertas y recordatorios, si los quieres también ahí.
- **Nota:** Las ofertas de Pro dependen de una campaña publicada desde el servidor. Versión nueva y Siri van en PANEL-53.
- **Código iPhone:** `Yala/App/Logic/PanelNoticeQueueLogic.swift:27`, `Yala/App/Logic/PanelNoticeQueueLogic.swift:29`, `Yala/App/Views/Panel/Components/OrphanedRecordsBanner.swift:14`
- **Código Web:** `webapp/src/client/app/Shell.tsx:716`

### El anillo de la nota usa otros colores (PANEL-49, baja)

- **En el iPhone:** Pasa de índigo a rosa según baja la nota.
- **En la web:** Cambia a ámbar por debajo de 75.
- **Ejemplo, y prueba de cierre:** Una nota de 70 sale en tono rosado en el iPhone y ámbar en la web.
- **Arreglo:** Web: usar la misma escala.
- **Código iPhone:** `Yala/App/Views/Panel/FinancialScoreView.swift:294`
- **Código Web:** `webapp/src/client/app/SaludFinanciera.tsx:51`, `webapp/src/client/app/SaludFinanciera.tsx:49`

### La tarjeta no se puede cerrar en la web (PANEL-29, baja)

- **En el iPhone:** Una «X» la cierra hasta que la tasa se mueva un 2 %.
- **En la web:** No hay «X»: sale siempre que haya diferencia.
- **Ejemplo, y prueba de cierre:** La cierras en el iPhone y sigue en la web.
- **Arreglo:** Web: añadir la «X» con la misma regla del 2 %, guardada en el navegador.
- **Código iPhone:** `Yala/App/Views/Panel/FXPnLCard.swift:134`, `Yala/App/Logic/FXPnLDismissal.swift:18`
- **Código Web:** `webapp/src/client/app/Panel.tsx:309`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.
