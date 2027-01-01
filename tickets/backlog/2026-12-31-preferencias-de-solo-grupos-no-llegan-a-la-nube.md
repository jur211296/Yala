---
id: 2026-12-31-preferencias-de-solo-grupos-no-llegan-a-la-nube
status: backlog
priority: low
area: "app, cloud, settings"
created: 2026-12-31
updated: 2026-12-31
source: Revisor con checklist de YAL-884.
toca:
  - Yala/App/Services/PreferenceSyncService.swift
---
# Lo que cambias en Ajustes usando solo Grupos puede no llegar a la web al activar Yala completo

**Qué le pasa a la persona.** Usa solo Grupos, cambia por ejemplo las horas de silencio y después activa Yala completo en la nube. En su iPhone siguen las suyas; la web podría enseñar las de fábrica.

**Leído en el código, sin reproducir en un teléfono.** En solo-grupos la puerta del iCloud clave-valor está cerrada y no guarda nada, pero `PreferenceSyncService.canPublish` responde que sí, y las subidas únicas marcan el valor como subido. Al activar en la nube, el traspaso (`PrefsCutoverDrain`) lee del iCloud clave-valor, donde ese valor no está. La activación privada sí lo cubre (`PrivateBirthKeyValueHandover`).

**Alcance.** Viene de antes de YAL-884: comparten el molde `InsightsVisibilityUpload`, `TemaEnLaCuenta`, `CifraGrandeStore`, `CicloDeCobroStore`, `TagOrderUpload` y `AvisosEnLaCuenta`.

## Cómo se sabe que está listo

1. Reproducirlo primero: solo Grupos, cambiar un ajuste, activar en la nube y mirar la web.
2. El valor del teléfono aparece en la web, con una prueba que lo fije.
