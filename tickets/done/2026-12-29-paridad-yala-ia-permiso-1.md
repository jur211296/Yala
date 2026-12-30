---
id: 2026-12-29-paridad-yala-ia-permiso-1
status: done
priority: high
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/ChatIA.tsx
  - webapp/src/client/app/Configurar.tsx
  - webapp/src/client/app/panel/InsightsIA.tsx
  - webapp/src/worker/ia.ts
---
# Paridad app y web: Yala IA: el mismo permiso y el mismo tono (1 de 2)

**Qué gana la persona.** Si quitas el permiso en el iPhone, la web también lo respeta.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-yala-ia-permiso-1`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- ¿La web debe pedir permiso antes de usar Yala IA? Recomendación: sí, con el mismo permiso guardado en la cuenta. Conviene resolverlo antes de encender Yala IA en la web.

## Arreglos

### La web usa Yala IA sin pedir el permiso que sí pide la app (BAN-07, alta)

- **En el iPhone:** Antes de usar el chat o los análisis pide permiso para enviar tus datos a la IA. En «Privacidad de Yala IA» lo quitas cuando quieras, por separado para captura, chat y análisis.
- **En la web:** No pide permiso ni enseña ningún interruptor: la primera pregunta ya envía tus datos, aunque en el iPhone hayas quitado el permiso.
- **Ejemplo, y prueba de cierre:** Quitas el permiso del chat en el iPhone. Entras a la web, preguntas «¿En qué gasté más?» y responde igual.
- **Arreglo:** Decidir: pedir el permiso en la web la primera vez y añadir «Privacidad de Yala IA» en Ajustes. El permiso de la app hoy no se sincroniza.
- **Nota:** Es alta por privacidad, no por un cálculo. El alta web no menciona la IA; no se leyó la política de privacidad pública.
- **Código iPhone:** `Yala/App/Views/Settings/AIPrivacySettingsView.swift:51`, `Yala/App/Views/Settings/AIPrivacySettingsView.swift:58`, `Yala/App/Views/Chat/ChatSheetView.swift:206`, `Yala/App/ViewModels/ChatAssistantViewModel.swift:91`
- **Código Web:** `webapp/src/client/app/ChatIA.tsx:172`, `webapp/src/client/app/panel/InsightsIA.tsx:69`, `webapp/src/worker/lecturas/preferencias.ts:228`

### El tono y el estilo que elegiste no valen en la web (BAN-44, media)

- **En el iPhone:** Eliges tono (normal, amable o directo con humor) y enfoque (equilibrado, ahorro o prudente); cambian el chat y el resumen de Estadísticas.
- **En la web:** No se elige y se ignora lo elegido en el iPhone.
- **Ejemplo, y prueba de cierre:** Con el tono directo y con humor en el iPhone, la web responde en tono normal.
- **Arreglo:** En la web: leer el tono y el enfoque sincronizados, añadirlos a las instrucciones y poner el selector.
- **Código iPhone:** `Yala/Services/ChatAssistantService.swift:490`, `Yala/Services/ChatAssistantService.swift:498`, `Yala/App/Views/Chat/YalaAIPersonalizeForm.swift:23`, `Yala/App/Services/AppPreferences.swift:452`, `Yala/App/Views/Settings/PersonalizationSettingsView.swift:149`, `Yala/App/Views/Settings/PersonalizationSettingsView.swift:156`, `Yala/App/Views/Settings/SmartInsightsSettingsView.swift:31`
- **Código Web:** `webapp/src/worker/ia.ts:363`, `(sin equivalente) webapp/src/client/app/ChatIA.tsx:246`, `webapp/src/client/app/Configurar.tsx:352`, `webapp/src/client/app/ChatIA.tsx:132`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-30 (YAL-861). Pruebas en `webapp/test/paridad2-yala-ia/` y `YalaTests/CloudSync/AIConsentAccountSyncTests.swift`.

- **BAN-07** La web pide permiso antes de usar Yala IA y lo guarda en la cuenta. Quitarlo en el iPhone lo quita en la web, y al revés; el servidor lo comprueba antes de cada llamada. «Privacidad y datos IA» en Ajustes quita voz y foto, Yala IA y el resumen por separado.
- **BAN-44** El tono y el enfoque de Ajustes llegan al chat y al resumen de Estadísticas.
- Falta para que funcione: aplicar `webapp/supabase/web9_20_permiso_yala_ia.sql` y desplegar la web. El viaje entre un iPhone y la web de verdad se comprueba entonces.
