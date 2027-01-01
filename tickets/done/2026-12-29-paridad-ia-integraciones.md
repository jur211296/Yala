---
id: 2026-12-29-paridad-ia-integraciones
status: done
priority: medium
area: "web, app, inbox"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Views/Panel/PanelView.swift
  - webapp/src/client/app/Configurar.tsx
  - webapp/src/client/app/Estadisticas.tsx
  - webapp/src/client/app/Panel.tsx
  - webapp/src/client/app/ajustes/CorreoYAlertas.tsx
  - webapp/src/client/app/panel/InsightsIA.tsx
  - webapp/src/client/i18n/areas/correoAlertas.ts
  - webapp/src/worker/app.ts
  - webapp/src/worker/ia.ts
---
# Paridad app y web: Tu IA conectada y las guías

**Qué gana la persona.** Ver y desconectar Claude, ChatGPT o Grok, con la guía de tu banco.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-ia-integraciones`: ahí está cada diferencia con su captura.

## Arreglos

### El resumen con IA sale solo en la app; en la web hay que pedirlo y está en el Panel (BAN-47, media)

- **En el iPhone:** En Estadísticas aparece solo al abrir, con el consejo de gastos hormiga. Se elige qué partes se ven.
- **En la web:** En el Panel, con un botón «Analizar con Yala IA». Tendencias y gastos hormiga también piden un toque. No se elige qué se ve.
- **Arreglo:** Decidir si la web lo pide sola a las cuentas Pro y añadir el ajuste de qué se ve.
- **Código iPhone:** `Yala/App/Views/Statistics/InsightsTabView.swift:273`, `Yala/App/Views/Settings/SmartInsightsSettingsView.swift:31`, `Yala/App/Views/Panel/Sheets/FinancialScoreDetailSheet.swift:166`
- **Código Web:** `webapp/src/client/app/Panel.tsx:313`, `webapp/src/client/app/estadisticas/Tendencias.tsx:129`, `webapp/src/client/app/Estadisticas.tsx:281`, `webapp/src/client/app/panel/InsightsIA.tsx:95`, `webapp/src/client/app/panel/InsightsIA.tsx:144`

### La web no permite ver ni desconectar Claude, ChatGPT o Grok (BAN-51, media)

- **En el iPhone:** Integraciones enseña cada asistente, desde cuándo está conectado, y deja conectar, volver a conectar y desconectar.
- **En la web:** No existe.
- **Ejemplo, y prueba de cierre:** Quieres cortar el acceso de una IA a tus datos y solo tienes el ordenador: no hay dónde.
- **Arreglo:** En la web: pantalla «Tu IA» con lo conectado, desconectar y los pasos para conectar.
- **Código iPhone:** `Yala/App/Views/Settings/Integraciones/IntegracionesView.swift:35`, `Yala/App/Views/Settings/Integraciones/IntegracionDetalleView.swift:74`, `Yala/App/Views/Settings/Integraciones/IntegracionDetalleView.swift:401`, `Yala/App/Views/Settings/Integraciones/IntegracionesView.swift`, `Yala/App/Views/Settings/ConectaTuIA/ConectaTuIAView.swift`, `Yala/Resources/es.lproj/Integraciones24.strings`
- **Código Web:** `(sin equivalente) webapp/src/client/app/Configurar.tsx:241`, `webapp/src/client/app/Configurar.tsx:241`

### La guía del correo es genérica en la web (BAN-52, baja)

- **En el iPhone:** Guía paso a paso para Gmail, Outlook o iCloud, con botón para abrirlos, comprobación del código de Gmail, ayuda si no llega nada y «Leer correos de alguien más».
- **En la web:** Tres pasos generales, con la dirección, el último correo y el código o enlace de Gmail.
- **Arreglo:** En la web: pestañas por proveedor con sus pasos y el enlace a las guías públicas.
- **Código iPhone:** `Yala/App/Views/Settings/BankEmailForwardingView.swift:487`, `Yala/App/Views/Settings/BankEmailForwardingView.swift:516`, `Yala/App/Views/Settings/BankEmailForwardingView.swift:561`, `Yala/App/Views/Settings/Integraciones/IntegracionDetalleView.swift:334`
- **Código Web:** `webapp/src/client/app/ajustes/CorreoYAlertas.tsx:222`, `webapp/src/client/i18n/areas/correoAlertas.ts:21`

### Cada IA puede hacer cosas distintas (BAN-54, baja)

- **En el iPhone:** Chat de la app: lee, apunta y crea con confirmación. No lee la Bandeja.
- **En la web:** Chat de la web: solo lee. El conector para Claude y otros lee lo mismo, además lee la Bandeja y deja un borrador (50 al día, 100 en espera).
- **Arreglo:** Decidir si el chat de la web debe poder, al menos, dejar un borrador como el conector.
- **Nota:** Va con BAN-08. El documento del conector dice que producción está escrita y aún sin desplegar.
- **Código iPhone:** `Yala/App/ViewModels/ChatAssistantViewModel.swift:775`
- **Código Web:** `mcp/src/inboxTool.ts:33`, `mcp/src/writeTool.ts:42`, `webapp/src/worker/ia.ts:363`, `gateway/src/ai/explore/tools.ts:41`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-31, YAL-884)

- **BAN-47:** decidido: en Estadísticas de la web el resumen sale solo con Pro y el permiso de Yala IA dado, con los topes del iPhone. Sin eso, sigue el botón. En Ajustes, «Qué sale en el resumen» elige qué partes se ven, y vale en los dos lados.
- **BAN-51:** «Tu IA» en Ajustes: qué está conectado y desde cuándo, desconectar, y los pasos para Claude, ChatGPT y Grok. Si hay otra IA conectada, también sale para poder cortarla.
- **BAN-52:** guía del correo por proveedor (Gmail, Outlook, iCloud), con el botón para abrirlo, la confirmación de Gmail, qué hacer si no llega nada y el enlace a la guía pública (solo en español). «Leer correos de alguien más» es en el iPhone un enlace a esta misma guía; en la web la guía ya está a la vista y sus pasos se repiten por cada remitente.
- **BAN-54:** ya estaba: el chat de la web apunta con confirmación desde YAL-861. No se repitió.

Falta desplegar `mcp/` antes que la web (lo hace Dan): «Tu IA» lee las conexiones del conector.

Pruebas: `webapp/test/paridad3-avisos-ia/` y `mcp/test/conectaTuIA/webConnections.test.ts`.
