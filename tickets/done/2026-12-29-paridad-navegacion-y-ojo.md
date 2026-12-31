---
id: 2026-12-29-paridad-navegacion-y-ojo
status: done
priority: medium
area: "web, app, panel"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Shared/AmountPrivacy.swift
  - webapp/src/client/app/Configurar.tsx
  - webapp/src/client/app/Shell.tsx
  - webapp/src/client/app/navegacion.ts
  - webapp/src/client/i18n/
  - webapp/src/client/i18n/areas/navegacion.ts
  - webapp/src/client/i18n/areas/panel.ts
---
# Paridad app y web: Navegación: el ojo, «Más» y el «+»

**Qué gana la persona.** Ocultar montos tapa lo mismo, y «Más» y el «+» ofrecen lo mismo.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-navegacion-y-ojo`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- ¿Qué tapa el botón del ojo? Recomendación: tapar todo, como la web.

## Arreglos

### El ojo tapa sitios distintos y no se recuerda entre los dos (PANEL-38, media)

- **En el iPhone:** Tapa los montos del Panel y de la lista de Compartido. Registros y Estadísticas siguen visibles.
- **En la web:** Tapa los montos en toda la web.
- **Ejemplo, y prueba de cierre:** Ocultas en el iPhone y abres Registros: se ven. En la web, no.
- **Arreglo:** Decidir una regla. Tapar todo, como la web, protege mejor.
- **Nota:** Cada aparato guarda el suyo.
- **Código iPhone:** `Yala/App/Views/Panel/PanelView.swift:1003`, `Yala/App/Views/Groups/GroupsContainerView.swift:611`
- **Código Web:** `webapp/src/client/app/Shell.tsx:196`, `webapp/src/client/app/Shell.tsx:607`, `webapp/src/client/app/Shell.tsx:676`, `webapp/src/client/app/Configurar.tsx:428`

### Las pestañas y «Más» no se personalizan en la web (PANEL-39, media)

- **En el iPhone:** Eliges hasta tres pestañas además de Panel, y en «Más» los dos accesos de «Arriba, en grande» y el orden de las secciones.
- **En la web:** Pestañas fijas: Panel, Registros, Planes, Grupos y Más. «Más» también es fijo.
- **Ejemplo, y prueba de cierre:** Si usas mucho Reportes, en el iPhone lo pones abajo; en la web queda siempre dentro de «Más» en el celular.
- **Arreglo:** Web: guardar pestañas y accesos en el navegador, o sincronizarlos desde la app.
- **Nota:** En la app se guardan por aparato.
- **Código iPhone:** `Yala/App/Views/Settings/TabBarConfigView.swift:11`, `Yala/App/Views/More/MoreEditorSheet.swift:12`, `Yala/App/Logic/VistaMas24/VistaMasArmado.swift:57`, `Yala/App/Views/Settings/TabBarConfigView.swift:42`, `Yala/App/Views/Settings/TabBarConfigView.swift:130`
- **Código Web:** `webapp/src/client/app/navegacion.ts:65`, `webapp/src/client/app/navegacion.ts:69`, `webapp/src/client/app/Shell.tsx:774`

### «Más» no lleva directo a cada pantalla (PANEL-40, baja)

- **En el iPhone:** Abre directo Tendencias, Distribución, Presupuestos, Pagos planificados, Cuotas, Metas y Comparativa, cada una con su descripción.
- **En la web:** Cuatro accesos: Bandeja, Estadísticas, Reportes y Yala IA, además de Buscar y Ajustes.
- **Ejemplo, y prueba de cierre:** Ir a Metas en el celular: un toque desde «Más» en la app; en la web, Planes y luego Metas.
- **Arreglo:** Web: añadir los accesos directos por secciones.
- **Nota:** El Flujo de caja entró en la web el 29-dic: ya se puede enlazar.
- **Código iPhone:** `Yala/App/Views/More/MoreView.swift:231`
- **Código Web:** `webapp/src/client/app/navegacion.ts:69`, `webapp/src/client/app/Shell.tsx:758`

### El «+» no ofrece voz, imagen ni Yala IA de entrada (PANEL-41, baja)

- **En el iPhone:** Un toque abre Manual, Voz, Imagen y Yala IA; mantenerlo presionado los despliega.
- **En la web:** Abre directo «Nuevo registro»; voz y foto están dentro.
- **Ejemplo, y prueba de cierre:** Registrar por voz: dos toques en el iPhone; en la web hay que abrir el formulario y cambiar de modo.
- **Arreglo:** Web: el mismo menú en el «+» del celular.
- **Código iPhone:** `Yala/App/Views/Shared/FABStackView.swift:91`, `Yala/App/Views/Shared/BotonMas.swift:19`, `Yala/App/Views/Shared/FABStackView.swift:84-101`, `Yala/App/Views/Shared/BotonMas.swift`
- **Código Web:** `webapp/src/client/app/Shell.tsx:789`, `webapp/src/client/app/Apuntar.tsx:67`, `webapp/src/client/app/Shell.tsx:623`, `webapp/src/client/app/Apuntar.tsx:505-524`

### Nombres distintos para lo mismo (PANEL-47, baja)

- **En el iPhone:** «Pagos planificados», «Planificación» y «Compartido».
- **En la web:** «Lo que viene», «Planes» en la barra del celular y «Grupos».
- **Arreglo:** Web: usar los nombres de la app.
- **Nota:** Son 16 idiomas.
- **Código iPhone:** `Yala/Resources/es.lproj/Localizable.strings:763`, `Yala/Resources/es.lproj/Localizable.strings:661`, `Yala/Resources/es.lproj/Localizable.strings:666`
- **Código Web:** `webapp/src/client/i18n/areas/panel.ts:54`, `webapp/src/client/i18n/areas/navegacion.ts:17`, `webapp/src/client/app/Shell.tsx:519`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-882)

- **PANEL-38.** El ojo tapa todos los montos en el iPhone, como en la web (decisión 9 de Jürgen): `AppPreferences.currency` y `number`
  devuelven el texto tapado, y la raíz de cada ventana baja `amountsHidden` a todas las pantallas y a sus hojas. El ejemplo del ticket
  (ocultar y abrir Registros) lo fija `PanelAmountsVisibilityUITests`, y el resto de pantallas, `OjoTapaTodoUITests`. Se siguen viendo el
  campo donde se escribe un monto, los ejemplos y lo que se comparte con otros. Cada aparato guarda el suyo.
- **PANEL-39.** La web guarda en el navegador, por persona, hasta tres pestañas además de Panel, los dos accesos grandes de «Más» y el
  orden de sus secciones («Personalizar», al final de «Más»).
- **PANEL-40.** «Más» lleva directo a cada pantalla, por secciones, con las de la app más Bandeja, Yala IA y Buscar.
- **PANEL-41.** El «+» del celular abre Manual, Voz, Imagen y Yala IA.
- **PANEL-47.** «Pagos planificados», «Planificación» y «Compartido» en los 16 idiomas, comparados con los textos de la app en la prueba.

Pruebas: `webapp/test/paridad3-navegacion-bienvenida/`, `YalaTests/Paridad3NavegacionBienvenida/`,
`YalaUITests/Paridad3NavegacionBienvenida/`. Capturas: `capturas/2026-12-30-paridad3-navegacion-bienvenida/`.
