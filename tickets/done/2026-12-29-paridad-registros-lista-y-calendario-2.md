---
id: 2026-12-29-paridad-registros-lista-y-calendario-2
status: done
priority: low
area: "web, app, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Records/Components/RecordDateSectionView.swift
  - webapp/src/client/app/FilaRegistro.tsx
  - webapp/src/client/app/Registros.tsx
  - webapp/src/client/app/RegistrosCalendario.tsx
  - webapp/src/client/app/format.ts
  - webapp/src/client/app/registro.ts
  - webapp/src/worker/lecturas/registros.ts
---
# Paridad app y web: Registros: la lista y el calendario (2 de 2)

**Qué gana la persona.** Separadores de mes, el mismo orden dentro del día y el calendario con las mismas barras.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-registros-lista-y-calendario-2`: ahí está cada diferencia con su captura.

## Arreglos

### La fila enseña los datos con otro formato (REG-35, baja)

- **En el iPhone:** Ingresos sin «+»; transferencias y ajustes en gris; cada etiqueta con su color; el nombre del grupo en los gastos compartidos; «Por cobrar» o «Cobrado»; sin nota, la segunda línea dice solo la cuenta; separa con «•».
- **En la web:** Ingresos con «+»; transferencias en el color del texto; todas las etiquetas en el mismo color; sin nombre de grupo ni «Por cobrar»; sin nota, la subcategoría sale dos veces; separa con «·».
- **Ejemplo, y prueba de cierre:** Taxi sin nota pagado con BCP: la app dice «Taxi / BCP» y la web, «Taxi / Taxi · BCP».
- **Arreglo:** No repetir la subcategoría, gris para transferencias y ajustes, color de cada etiqueta y cápsula con el grupo.
- **Código iPhone:** `Yala/App/Views/Records/Components/RecordRowView.swift:75`, `Yala/App/Views/Records/Components/RecordRowView.swift:128`, `Yala/App/Views/Records/Components/RecordRowView.swift:264`, `Yala/App/Views/Records/Components/RecordRowView.swift:380`
- **Código Web:** `webapp/src/client/app/registro.ts:30`, `webapp/src/client/app/FilaRegistro.tsx:59`, `webapp/src/client/app/FilaRegistro.tsx:70`

### La fecha de cada día se escribe distinto (REG-36, baja)

- **En el iPhone:** «vie 17 oct», también para hoy y ayer.
- **En la web:** «Hoy», «Ayer» o «viernes, 17 de octubre».
- **Arreglo:** Elegir una forma para las dos.
- **Código iPhone:** `Yala/App/Views/Records/Components/RecordDateSectionView.swift:88`, `Yala/App/Views/Records/Components/RecordDateSectionView.swift:87`, `Yala/App/Views/Records/Components/RecordDateSectionView.swift:94`
- **Código Web:** `webapp/src/client/app/format.ts:87`, `webapp/src/client/app/format.ts:96`

### Las barras del calendario no se comparan contra lo mismo (REG-43, baja)

- **En el iPhone:** El día más alto del período entero marca la barra llena.
- **En la web:** La marca el día más alto del mes a la vista, y ninguna barra baja de un mínimo.
- **Ejemplo, y prueba de cierre:** Con «Este año», un día de S/ 200.00 en marzo y un máximo anual de S/ 2,000.00: la barra sale al 10 % en la app; en la web al 100 % si es el máximo de marzo.
- **Arreglo:** Usar el máximo del período.
- **Código iPhone:** `Yala/App/Views/Records/Components/RecordsCalendarView.swift:366`
- **Código Web:** `webapp/src/client/app/RegistrosCalendario.tsx:64`, `webapp/src/client/app/RegistrosCalendario.tsx:123`

### Moverse por el calendario funciona distinto (REG-44, baja)

- **En el iPhone:** Solo llega a los meses con datos; un menú salta a cualquier mes; se puede deslizar; al elegir un día se pliega a su semana; los períodos cortos salen como semanas seguidas; cambiar de mes suelta el día elegido.
- **En la web:** Flechas de mes por todo el período aunque no haya datos; sin menú; cambiar de mes deja la lista en el día anterior.
- **Ejemplo, y prueba de cierre:** Con «Todo el tiempo» y datos de un año: la web deja retroceder 10 años de meses vacíos. Si eliges el 5 de mayo y pasas a junio, abajo siguen los registros del 5 de mayo.
- **Arreglo:** Acotar a los datos, añadir el menú de meses y soltar el día al cambiar de mes.
- **Código iPhone:** `Yala/App/Views/Records/Components/RecordsCalendarView.swift:102`, `Yala/App/Views/Records/Components/RecordsCalendarView.swift:277`, `Yala/App/Views/Records/Components/RecordsCalendarView.swift:337`
- **Código Web:** `webapp/src/client/app/RegistrosCalendario.tsx:72`, `webapp/src/client/app/Registros.tsx:468`, `webapp/src/client/app/registro.ts:101`

### La pregunta de borrar no dice el importe en la web (REG-48, baja)

- **En el iPhone:** «¿Eliminar «Uber · S/ 26»?»
- **En la web:** «¿Eliminar «Uber»?»
- **Arreglo:** Añadir el importe al nombre.
- **Código iPhone:** `Yala/App/Views/Records/Components/RecordRowContextMenu.swift:71`
- **Código Web:** `webapp/src/client/app/Registros.tsx:752`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-866)

Todo en la web; la app no cambia.

- **REG-35:** «Taxi / BCP» sin nota, «Uber / Taxi • BCP» con ella; ingresos sin «+»; transferencias y ajustes en gris; cada etiqueta con su
  color; el grupo en su cápsula (y en vez de «Grupos PEN»); «Por cobrar» y «Cobrado».
- **REG-36:** «vie, 17 oct» en las dos, también hoy y ayer, y con el año si es otro. Es la forma que Jürgen eligió para la app en la revisión
  2.3 (decisión 17).
- **REG-43:** la barra se compara con el día más alto de todo el período, sin mínimo.
- **REG-44:** el calendario va del primer mes con registros al último, tiene menú de meses y cambiar de mes suelta el día. Plegarse a la semana,
  deslizar y las semanas seguidas en los períodos cortos quedan solo en la app: el arreglo pedido no los incluía.
- **REG-48:** «¿Eliminar «Uber · S/ 26.00»?», con los decimales que eligió la persona.

Pruebas: `webapp/test/paridad3-registros-lista/`.
