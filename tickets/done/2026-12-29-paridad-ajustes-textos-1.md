---
id: 2026-12-29-paridad-ajustes-textos-1
status: done
priority: low
area: "web, app, settings"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Profile/PersonalDetailsView.swift
  - webapp/src/client/app/Configurar.tsx
  - webapp/src/client/i18n
---
# Paridad app y web: Ajustes: los mismos nombres y sin notas viejas (1 de 2)

**Qué gana la persona.** Fuera las notas de cuando la web era solo de lectura.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-ajustes-textos-1`: ahí está cada diferencia con su captura.

## Arreglos

### La misma lista se llama distinto (AJU-32, baja)

- **En el iPhone:** «Navegadores conectados».
- **En la web:** «Sesiones web».
- **Arreglo:** Usar «Navegadores conectados» en los dos.
- **Código iPhone:** `Yala/Resources/es.lproj/Localizable.strings`, `Yala/App/Views/ConnectedBrowsers/ConnectedBrowsersView.swift`
- **Código Web:** `webapp/src/client/i18n/es.ts:149`

### La pantalla de perfil se llama distinto (AJU-37, baja)

- **En el iPhone:** «Editar perfil» abre «Detalles personales».
- **En la web:** «Editar perfil» en los dos sitios.
- **Arreglo:** Usar «Editar perfil» como título también en la app.
- **Código iPhone:** `Yala/App/Views/Profile/PersonalDetailsView.swift:101`, `Yala/App/Views/Profile/ProfileView.swift:1553`
- **Código Web:** `webapp/src/client/i18n/areas/preferencias.ts:13`

### La Gota tiene un solo interruptor (AJU-38, baja)

- **En el iPhone:** Cuatro: mostrarla, en pantallas vacías, en presupuestos y en grupos.
- **En la web:** Uno, y solo para este navegador.
- **Arreglo:** Añadir los otros tres y leer los de la app.
- **Código iPhone:** `Yala/App/Views/Settings/YalaIAMascota/YalaIAMascotaSettingsView.swift:32`, `Yala/App/Views/Settings/YalaIAMascota/YalaIAMascotaSettingsView.swift:46`
- **Código Web:** `webapp/src/client/app/Configurar.tsx:450`, `webapp/src/client/i18n/areas/mascota.ts:16`

### Los ajustes de personalización no se explican en la web (AJU-40, baja)

- **En el iPhone:** Debajo de cada ajuste dice qué cambia y dónde se ve.
- **En la web:** Solo el nombre y el valor.
- **Arreglo:** Añadir las mismas explicaciones cortas.
- **Código iPhone:** `Yala/App/Views/Settings/PersonalizationSettingsView.swift:232`, `Yala/App/Views/Settings/PersonalizationSettingsView.swift:256`, `Yala/App/Views/Settings/PersonalizationSettingsView.swift:266`
- **Código Web:** `webapp/src/client/app/Configurar.tsx:361`, `webapp/src/client/app/Configurar.tsx:383`

### Una nota dice que se cambian en el iPhone cosas que ya se cambian aquí (AJU-42, baja)

- **En el iPhone:** Todo se cambia en Ajustes.
- **En la web:** «Categorías, cuentas, divisas, avisos y Yala Pro se cambian en tu iPhone.», bajo pantallas donde categorías, cuentas y avisos ya se editan.
- **Arreglo:** Dejar solo moneda y Yala Pro, en 16 idiomas.
- **Código iPhone:** `Yala/App/Views/Profile/ProfileView.swift:1658`
- **Código Web:** `webapp/src/client/app/Configurar.tsx:499`, `webapp/src/client/i18n/es.ts:169`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-31, YAL-883)

- **AJU-32:** «Navegadores conectados» en los dos lados.
- **AJU-37:** la pantalla de la app se titula «Editar perfil».
- **AJU-38:** los cuatro interruptores de la mascota están en la web y viajan en la cuenta.
- **AJU-40:** cada ajuste lleva la explicación de la app. «Iconos coloridos» apagado ya quita el color también en la web.
- **AJU-42:** ya estaba hecho por YAL-859: la nota solo nombra Yala Pro, porque la moneda ya se cambia en la web. Queda fijado con una prueba.

Pruebas: `webapp/test/paridad3-perfil-ajustes/` y `YalaTests/Paridad3PerfilAjustes/`.
