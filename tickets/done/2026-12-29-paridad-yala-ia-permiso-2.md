---
id: 2026-12-29-paridad-yala-ia-permiso-2
status: done
priority: medium
area: "web, inbox, settings, statistics"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/ChatIA.tsx
  - webapp/src/client/app/ajustes/Listas.tsx
  - webapp/src/client/i18n/areas/ia.ts
  - webapp/src/client/i18n/areas/reportes.ts
  - webapp/src/worker/ia.ts
---
# Paridad app y web: Yala IA: el mismo permiso y el mismo tono (2 de 2)

**Qué gana la persona.** Si quitas el permiso en el iPhone, la web también lo respeta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-yala-ia-permiso-2`: ahí está cada diferencia con su captura.

## Arreglos

### No hay «Privacidad y datos IA» ni «Comercios en común» (AJU-20, media)

- **En el iPhone:** Decides qué funciones de IA usan tus datos y si aportas nombres de comercios.
- **En la web:** No aparece ninguno de los dos.
- **Arreglo:** Añadir la misma explicación y el permiso antes del primer uso de IA en la web.
- **Nota:** Falta comprobar en vivo si un permiso apagado en el iPhone frena la IA de la web; en su código no hay rastro.
- **Código iPhone:** `Yala/App/Views/Profile/ProfileView.swift:1898`, `Yala/App/Views/Settings/AIPrivacySettingsView.swift:41`, `Yala/Resources/es.lproj/ComerciosEnComun.strings`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:695`, `webapp/src/client/app/ChatIA.tsx:132`

### La conversación se pierde al recargar la web (BAN-43, media)

- **En el iPhone:** Se conserva todo el día y se borra al cambiar de día. «Nueva conversación» se puede deshacer.
- **En la web:** Se pierde al recargar o cerrar la pestaña; «Nueva conversación» no se puede deshacer.
- **Arreglo:** En la web: guardarla en el navegador hasta la medianoche y borrarla al cerrar sesión.
- **Nota:** Ninguno de los dos guarda conversaciones de días anteriores.
- **Código iPhone:** `Yala/App/ViewModels/ChatAssistantViewModel.swift:519`, `Yala/App/ViewModels/ChatAssistantViewModel.swift:722`, `Yala/App/Views/Chat/ChatSheetView.swift:234`
- **Código Web:** `webapp/src/client/app/ChatIA.tsx:26`, `webapp/src/client/app/ChatIA.tsx:209`

### La web no dice cuántas preguntas te quedan (BAN-49, baja)

- **En el iPhone:** Avisa cuando quedan 10 o menos de las 75 del día y, al agotarlas, cambia la caja por «Vuelve mañana».
- **En la web:** No avisa antes; al llegar al límite sale un mensaje y la caja sigue activa.
- **Arreglo:** En la web: enseñar las que quedan.
- **Nota:** El tope es 75 al día en los dos. La web cuenta por cuenta y la app lleva además su contador en el teléfono.
- **Código iPhone:** `Yala/App/ViewModels/ChatAssistantViewModel.swift:503`, `Yala/App/Views/Chat/ChatSheetView.swift:168`, `Yala/Services/ChatAssistantService.swift:39`
- **Código Web:** `webapp/src/client/app/ChatIA.tsx:229`, `webapp/src/client/i18n/areas/ia.ts:21`, `gateway/src/policy.ts:42`

### El saludo y los avisos del chat son distintos (BAN-50, baja)

- **En el iPhone:** Saluda con tres caminos: anotar, preguntar o crear. Dice «Yala IA puede cometer errores.»
- **En la web:** «Leo tus registros, presupuestos y cuentas para responderte.» y «…Revisa las cifras importantes en tu iPhone.»
- **Arreglo:** En la web: quitar la mención al iPhone, porque las cifras se pueden revisar en la propia web.
- **Código iPhone:** `Yala/App/Views/Chat/ChatSheetView.swift:347`, `Yala/App/Views/Chat/ChatSheetView.swift:436`
- **Código Web:** `webapp/src/client/app/ChatIA.tsx:261`, `webapp/src/client/i18n/areas/ia.ts:10`, `webapp/src/client/i18n/areas/ia.ts:17`

### En alemán la IA se llama de otra forma (EST-74, baja)

- **En el iPhone:** La app en alemán dice «Yala KI».
- **En la web:** El botón dice «Yala IA fragen», con el nombre en español.
- **Arreglo:** Cambiarlo a «Yala KI fragen».
- **Nota:** Brecha del 28-dic. El resto de la web ya usa «Yala KI».
- **Código iPhone:** `Yala/Resources/de.lproj/Localizable.strings:781`
- **Código Web:** `webapp/src/client/i18n/areas/reportes.ts:297`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-30 (YAL-861). Pruebas en `webapp/test/paridad2-yala-ia/`.

- **AJU-20** Ajustes tiene «Privacidad y datos IA» y «Comercios en común». En la web, Comercios en común solo explica qué es: se activa en el iPhone.
- **BAN-43** La conversación sigue ahí al recargar y se borra al cambiar de día. «Nueva conversación» se puede deshacer.
- **BAN-49** Se ve cuántas preguntas quedan cuando faltan pocas, y qué pasa al agotarlas. Se cuentan en cada navegador, como en cada iPhone.
- **BAN-50** El saludo ofrece tres caminos: apuntar, preguntar y crear.
- **EST-74** El botón de Estadísticas dice lo correcto en alemán y en los otros cuatro idiomas que tenían el mismo fallo.
