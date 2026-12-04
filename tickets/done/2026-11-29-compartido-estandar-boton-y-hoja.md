---
id: 2026-11-29-compartido-estandar-boton-y-hoja
status: done
priority: high
area: "compartido, registro, bandeja"
created: 2026-11-29
updated: 2026-11-29
---
# Un solo botón «Compartido» en todos los registros y hoja nueva para elegir grupo o persona

Pedido de Jürgen (29-nov-2026, cinco capturas del iPhone): que desde todos lados se llegue igual al gasto compartido, con
un acceso fácil de entender y de recordar.

## Qué se hizo

- **Un único botón «Compartido», arriba de la descripción** en todos los registros (Jürgen eligió la opción B tras ver
  capturas de las dos ubicaciones). Sin nada elegido dice «👤 Yo»: el gasto es tuyo y se toca para compartirlo. Con un
  grupo o una persona, su avatar y su nombre. Relleno índigo suave. Componente único:
  `Yala/App/Views/Compartido/AccesoCompartido/CompartidoBoton.swift`. La fila de abajo (fecha · cuenta · #) queda como
  antes y la cuenta se lee entera.
  - **Bandeja** (editar un borrador): reemplaza al chip «Grupo». Elegir marca el botón y «Guardar» convierte, como antes;
    «No compartir» en la hoja lo quita.
  - **Editar gasto** de un registro guardado: reemplaza al enlace «Convertir a gasto compartido». Con «Mi parte» o con
    cambios sin guardar se ve apagado y dice por qué, como antes.
  - **Nuevo registro**: botón nuevo. Elegir pasa al formulario compartido con lo escrito (monto, moneda, descripción,
    fecha, cuenta y categoría). Con «Mi parte», apagado.
  - **Esto leí** (Foto y Voz): botón nuevo en la tarjeta, si el borrador se puede convertir.
  - **Gasto dentro de Compartido**: el selector de arriba es el mismo botón, ahora también con un solo grupo.
- **Hoja nueva** al tocarlo (por dentro de `GroupPickerSheet`, la heredan todos sus llamadores): «Grupo | Persona»
  arriba; en Grupo, «Crear grupo» y los grupos como bolitas; en Persona, «Escribir un nombre» y las personas. Orden por
  el gasto más reciente; 3-4 bolitas por fila (2 con texto grande). Abre en lo elegido, si no en el último lado usado, si
  no en Grupo; un lado sin nada que enseñar cede al otro.
- **«Crear grupo»** (opción A de Jürgen): cierra el formulario y abre crear grupo en Compartido; al crearlo, el gasto del
  grupo nuevo, vacío.
- **Botón + sin «Grupo»** (pedido de Jürgen dentro del encargo): el menú del + del Panel, Estadísticas y Registros ya no
  ofrece «Grupo»; el de dentro de un grupo se queda. Se retiró la hoja «Para dividir un gasto, primero crea un grupo»,
  que solo usaba esa opción.
- La lógica de convertir, Mi parte, miembros, monedas y sync no cambia: solo el acceso.

## Pruebas

- Unitarias: `YalaTests/CompartidoEstandar/AccesoCompartidoLogicTests` (orden, segmento inicial, columnas, estados del
  botón, 16 idiomas y voseo).
- Interfaz: `YalaUITests/CompartidoEstandar/CompartidoEstandarUITests` (Nuevo registro, Editar gasto, Bandeja, gasto
  dentro de Compartido) y las capturas `CompartidoEstandarCapturasUITests`.

## Pendiente o fuera

- La fila de varios borradores de Voz y Foto (`MultiDraftReviewList`) no lleva el botón: cada borrador se abre con «Ver
  todo», donde sí está.
- Claves sin uso que quedan en tablas que este encargo no toca: `bandejaChipGrupo.*` (BandejaChipGrupo.strings),
  `panel.fabGroup` y las de la hoja «primero crea un grupo» (Localizable.strings), `inbox.convertToShared`.
- La marca del último lado usado (`accesoCompartido.ultimoSegmento`) no la borra «Vaciar datos»: es una costumbre de la
  hoja, sin datos.
