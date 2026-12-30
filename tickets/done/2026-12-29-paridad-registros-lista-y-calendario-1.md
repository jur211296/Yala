---
id: 2026-12-29-paridad-registros-lista-y-calendario-1
status: done
priority: medium
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - shared-core/src/toolCore.ts
  - webapp/src/client/app/FilaRegistro.tsx
  - webapp/src/client/app/Registros.tsx
  - webapp/src/client/app/RegistrosCalendario.tsx
  - webapp/src/client/styles.css
  - webapp/src/worker/lecturas/registros.ts
---
# Paridad app y web: Registros: la lista y el calendario (1 de 2)

**Qué gana la persona.** Separadores de mes, el mismo orden dentro del día y el calendario con las mismas barras.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-registros-lista-y-calendario-1`: ahí está cada diferencia con su captura.

## Arreglos

### En el celular, el detalle sale cortado si lo abres desde el calendario (REG-69, media)

- **En el iPhone:** El detalle ocupa el ancho de la pantalla, se abra desde la lista o desde el calendario.
- **En la web:** Con la vista de calendario puesta, la página se ensancha y el detalle del registro sale cortado a la derecha: no se ve la «X» de cerrar ni los valores completos.
- **Ejemplo, y prueba de cierre:** Web en un celular de 390 px: calendario, tocar «Uber». La página pasa a medir 444 px y los valores de «Tipo» y «Fecha» se cortan.
- **Arreglo:** En la web: la tabla para lectores de pantalla (solo-lectores) no respeta el ancho de 1 px y ensancha la página. Envolverla en un contenedor con esa clase.
- **Nota:** Visto y medido el 29-dic en la web local. El calendario de Pagos usa la misma tabla; ahí no se probó.
- **Código iPhone:** `Yala/App/Views/Records/RecordsView.swift`
- **Código Web:** `webapp/src/client/app/RegistrosCalendario.tsx:141`, `webapp/src/client/styles.css:282`

### Faltan los separadores de mes en la web (REG-32, media)

- **En el iPhone:** Cuando la lista cruza meses, cada uno lleva su cabecera fija con el número de registros y lo gastado, y un menú para saltar a otro mes.
- **En la web:** Solo hay cabeceras de día.
- **Ejemplo, y prueba de cierre:** Con «Este año», ver lo gastado en octubre: en la app está en la cabecera «Octubre 2026 · 182 registros · S/ -6,420.00»; en la web hay que cambiar el período.
- **Arreglo:** Cabecera de mes con total; los totales por día ya vienen del servidor.
- **Código iPhone:** `Yala/App/Views/Statistics/RecordsTabView.swift:498`, `Yala/App/Views/Records/Components/RecordsMonthSeparator.swift:1`
- **Código Web:** `webapp/src/client/app/Registros.tsx:419`

### El orden dentro de un mismo día no coincide (REG-33, baja)

- **En el iPhone:** Primero lo último que registraste, tenga la hora que tenga.
- **En la web:** Primero lo de hora más tardía; a igual hora, un orden interno sin sentido para la persona.
- **Ejemplo, y prueba de cierre:** Hoy registras un almuerzo de las 13:00 y después un desayuno de las 08:00: la app pone arriba el desayuno y la web, el almuerzo.
- **Arreglo:** Ordenar por día y, dentro del día, por cuándo se creó. Afecta al paginado.
- **Nota:** Lo importado en la web entra a mediodía, así que un día entero importado sale en un orden sin relación con el archivo.
- **Código iPhone:** `Yala/Services/FilterService.swift:263`
- **Código Web:** `webapp/src/worker/lecturas/registros.ts:324`, `shared-core/src/toolCore.ts:497`

### La web carga la lista de 50 en 50 (REG-34, baja)

- **En el iPhone:** Todos los registros del período están en la lista, sin botones.
- **En la web:** 50 y un botón «Cargar más».
- **Ejemplo, y prueba de cierre:** Mes de 180 registros: en la web hay que tocar «Cargar más» tres veces.
- **Arreglo:** Cargar el siguiente tramo solo al llegar al final.
- **Código iPhone:** `Yala/Services/FilterService.swift:252`
- **Código Web:** `webapp/src/client/app/Registros.tsx:536`, `webapp/src/worker/lecturas/registros.ts:324`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-866)

Todo en la web; la app ya lo hacía.

- **REG-69:** la tabla para lectores de pantalla va dentro de una caja y ya no ensancha la página: 454 px antes y 390 px ahora, con el detalle
  abierto desde el calendario en un celular de 390 px. Una regla de `styles.css` cubre las otras tablas iguales (Pagos, Metas, Presupuestos…).
- **REG-32:** si la lista cruza meses, cada uno lleva su cabecera fija con el recuento y lo gastado, y un menú para ir a otro mes. El menú no
  dice los importes, porque lo pinta el sistema y el ojo no podría taparlos.
- **REG-33:** por día y, dentro del día, primero lo último que se apuntó (`ToolContext.porDiaYCreacion`; el conector y Yala IA siguen por
  fecha y hora). Al importar, las filas de un mismo día siguen el orden del archivo.
- **REG-34:** el tramo siguiente se pide solo al acercarse al final. El botón queda para reintentar un fallo.

Pruebas: `webapp/test/paridad3-registros-lista/`.
