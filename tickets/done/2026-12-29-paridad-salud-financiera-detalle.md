---
id: 2026-12-29-paridad-salud-financiera-detalle
status: done
priority: medium
area: "web, panel"
created: 2026-12-29
updated: 2026-12-30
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

## Resolución (30-dic-2026, YAL-893)

- **PANEL-27.** En la hoja de la nota, las cápsulas bajan a su parte y cada presupuesto, pago y cuenta en negativo abre el suyo. Están los
  botones para crear un presupuesto, ajustar un límite, ver en Registros, revisar pagos, agregar uno y registrar. Atrás devuelve la hoja.
- **PANEL-28.** Las sugerencias del iPhone, con sus reglas: Comida pasada en 3 de los últimos 4 períodos (640, 520, 310 y 610 con un límite
  de 500) propone 550 en los dos lados. También dónde recortar, por qué categoría empezar, cobros que se repiten, ingresos que esperas,
  cuentas en negativo y la lista de pagos pendientes. El resumen con IA, con Yala Pro, lleva a Estadísticas, donde se pide.
- **PANEL-34.** El Panel avisa de los registros sin cuenta y los pasa a la que se elija. Los de un grupo se arreglan en el iPhone. Las
  ofertas de Pro y los recordatorios no se llevaron: el ticket los deja a elección de Jürgen.
- **PANEL-49.** El anillo y las barras van de índigo a rosa con los dos colores y la mezcla del iPhone.
- **PANEL-29.** La «X» cierra la tarjeta de tipo de cambio hasta que la tasa se mueva un 2 %. Se guarda en el navegador, por persona.

De paso: el ojo tapa también los montos que van dentro de una frase en esa hoja, y las entradas y salidas del mes del Panel y «Lo que te
queda» ya no cuentan los registros sin cuenta, como en el iPhone.

**SQL:** `webapp/supabase/web9_30_paridad_sin_cuenta.sql`, sin aplicar. Va después de web9_07 y antes de desplegar la web.
