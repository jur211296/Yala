---
id: 2026-12-29-paridad-perfil-y-apariencia-2
status: done
priority: medium
area: "web, settings"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Configurar.tsx
  - webapp/src/client/app/apuntar/CapturaIA.tsx
  - webapp/src/client/app/preferencias.ts
  - webapp/src/client/app/simbolos.ts
  - webapp/src/worker/lecturas/preferencias.ts
---
# Paridad app y web: Perfil, temas y tamaño de letra (2 de 2)

**Qué gana la persona.** Foto, temas, símbolos y la letra del navegador.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-perfil-y-apariencia-2`: ahí está cada diferencia con su captura.

## Arreglos

### Faltan los textos de ayuda, la línea de promedio y el campo en que se abre el teclado (AJU-18, media)

- **En el iPhone:** «Textos de ayuda», «Línea de promedio en las gráficas» y «Abrir el teclado en».
- **En la web:** No están en Ajustes.
- **Arreglo:** Añadir la línea de promedio y los textos de ayuda. El teclado solo tiene sentido en el celular.
- **Código iPhone:** `Yala/App/Views/Settings/PersonalizationSettingsView.swift:237`, `Yala/App/Views/Settings/PersonalizationSettingsView.swift:244`, `Yala/App/Views/Settings/PersonalizationSettingsView.swift:279`
- **Código Web:** `webapp/src/client/app/Configurar.tsx:361`, `webapp/src/worker/lecturas/preferencias.ts:230`

### El nombre admite más letras en la web (AJU-34, baja)

- **En el iPhone:** Hasta 30 caracteres, con contador. Vacío, queda «Usuario».
- **En la web:** Hasta 60, sin contador. Vacío, no se guarda.
- **Ejemplo, y prueba de cierre:** Nombre de 40 letras escrito en la web: al editarlo en la app pasa del tope.
- **Arreglo:** Tope de 30 y el mismo trato del nombre vacío.
- **Código iPhone:** `Yala/App/Views/Profile/PersonalDetailsView.swift:64`, `Yala/App/Views/Profile/PersonalDetailsView.swift:228`, `Yala/App/Views/Profile/PersonalDetailsView.swift:775`
- **Código Web:** `webapp/src/client/app/Configurar.tsx:577`, `webapp/src/worker/lecturas/preferencias.ts:267`

### No puedes poner una foto (AJU-35, baja)

- **En el iPhone:** El avatar puede ser símbolo, emoji, iniciales o foto.
- **En la web:** Símbolo, emoji o iniciales.
- **Arreglo:** Si se quiere, guardarla en la cuenta en lugar de en cada aparato.
- **Nota:** La app avisa de que la foto se queda en ese dispositivo.
- **Código iPhone:** `Yala/App/Views/Profile/PersonalDetailsView.swift:74`, `Yala/App/Views/Profile/PersonalDetailsView.swift:707`
- **Código Web:** `webapp/src/client/app/Configurar.tsx:535`

### Hay menos símbolos para el avatar (AJU-36, baja)

- **En el iPhone:** 36 símbolos.
- **En la web:** 28 símbolos.
- **Arreglo:** Igualar la lista.
- **Código iPhone:** `Yala/App/Views/Profile/PerfilPersonalizacion/ProfileStyle.swift:107`
- **Código Web:** `webapp/src/client/app/preferencias.ts:370`, `webapp/src/client/app/Configurar.tsx:591`

### No puedes elegir el idioma en que hablas (AJU-41, baja)

- **En el iPhone:** «Idioma de voz», aparte del idioma de la app.
- **En la web:** Dicta en el idioma de la web.
- **Arreglo:** Añadir el selector junto a Idioma.
- **Código iPhone:** `Yala/App/Views/Settings/PersonalizationSettingsView.swift:196`
- **Código Web:** `webapp/src/client/app/Configurar.tsx:480`, `webapp/src/worker/ia.ts:596`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-31, YAL-883)

- **AJU-18:** «Línea de promedio en las gráficas» y «Textos de ayuda» se cambian en la web y valen en los dos lados. «Abrir el teclado en» se queda en el celular, como decía el ticket.
- **AJU-34:** tope de 30 letras con contador; vacío, queda «Usuario».
- **AJU-35:** la web admite foto. Se queda en ese navegador, como en cada aparato de la app, y se borra al salir. Subirla a la cuenta sería un dato personal nuevo en el servidor: no se hizo.
- **AJU-36:** los 36 símbolos, en el orden de la app.
- **AJU-41:** «Idioma de voz» junto a Idioma; vale para apuntar, dividir una boleta y dictar en el chat.

Pruebas: `webapp/test/paridad3-perfil-ajustes/` y `YalaTests/Paridad3PerfilAjustes/`.
