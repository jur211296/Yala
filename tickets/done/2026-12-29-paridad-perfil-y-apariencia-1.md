---
id: 2026-12-29-paridad-perfil-y-apariencia-1
status: done
priority: medium
area: "web, settings"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app.css
  - webapp/src/client/styles.css
  - webapp/src/client/tema.ts
---
# Paridad app y web: Perfil, temas y tamaño de letra (1 de 2)

**Qué gana la persona.** Foto, temas, símbolos y la letra del navegador.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-perfil-y-apariencia-1`: ahí está cada diferencia con su captura.

## Arreglos

### Los temas no son los mismos ni viajan (AJU-27, media)

- **En el iPhone:** Nueve temas: Sistema, Claro, Oscuro y Liquid Glass gratis; Indigo, Rosa, Teal, Minimalista y Traslúcido con Pro.
- **En la web:** Cuatro: Como el sistema, Claro, Oscuro y Liquid Glass, guardados en este navegador.
- **Ejemplo, y prueba de cierre:** Con Pro y tema Rosa. App: rosa. Web: el del sistema.
- **Arreglo:** Añadir los cinco temas Pro a la web y, si se quiere, seguir el elegido en la app.
- **Código iPhone:** `Yala/App/Views/Shared/UIHelpers.swift:116`, `Yala/App/Views/Shared/UIHelpers.swift:171`, `Yala/App/Views/Settings/ThemeSettingsView.swift:85`
- **Código Web:** `webapp/src/client/tema.ts:14`, `webapp/src/client/app/Configurar.tsx:459`

### La web no sigue el tamaño de letra del navegador (AJU-52, media)

- **En el iPhone:** El texto crece con el tamaño de letra del iPhone.
- **En la web:** Los tamaños son fijos: la letra solo crece con el zoom de la página.
- **Ejemplo, y prueba de cierre:** Letra del navegador al doble: el texto de la web no cambia.
- **Arreglo:** Pasar los tamaños a unidades relativas.
- **Nota:** 482 tamaños fijos en las hojas de estilo y 8 relativos. No se probó en un navegador.
- **Código iPhone:** `Yala/App/Theme/DesignTokens.swift:707`
- **Código Web:** `webapp/src/client/styles.css:250`, `webapp/src/client/styles.css:277`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-31, YAL-883)

- **AJU-27:** los cinco temas Pro están en la web, con su candado, y la web sigue el tema del iPhone mientras en ese navegador no se elija otro. Con Pro y Rosa, las dos salen en Rosa. Elegir en la web no cambia el teléfono.
- **AJU-52:** la letra de toda la web sigue a la del navegador; con la letra al doble, el texto mide el doble y la página pasa a menos columnas.

Pruebas: `webapp/test/paridad3-perfil-ajustes/` y `YalaTests/Paridad3PerfilAjustes/`.
