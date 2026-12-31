---
id: 2026-12-29-paridad-bandeja-textos
status: done
priority: low
area: "web, inbox"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Bandeja.tsx
  - webapp/src/client/app/BandejaDetalle.tsx
  - webapp/src/client/i18n/areas/bandeja.ts
---
# Paridad app y web: Bandeja: los mismos nombres y el vacío

**Qué gana la persona.** Mismos nombres, mismo detalle y la invitación a conectar tu IA.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-bandeja-textos`: ahí está cada diferencia con su captura.

## Arreglos

### La misma pantalla y los mismos avisos se llaman distinto (BAN-28, baja)

- **En el iPhone:** «Bandeja de Entrada»; en vacío habla de voz, fotos, Apple Pay y Siri.
- **En la web:** «Bandeja»; en vacío habla también del correo.
- **Arreglo:** Elegir un nombre y un texto, y usarlos en los dos.
- **Código iPhone:** `Yala/Resources/es.lproj/Localizable.strings:1979`, `Yala/Resources/es.lproj/MascotaBandeja.strings:4`
- **Código Web:** `webapp/src/client/app/Bandeja.tsx:259`, `webapp/src/client/app/Bandeja.tsx:348`, `webapp/src/client/i18n/areas/bandeja.ts:70`

### El detalle enseña distinto lo que llegó y lo seguro que está (BAN-29, baja)

- **En el iPhone:** Solo avisa cuando está poco seguro (menos del 70 %); el texto original sale al tocar el origen.
- **En la web:** Siempre un bloque «Confianza» con porcentajes y otro con lo que llegó.
- **Arreglo:** En la web: enseñar la confianza solo cuando es baja.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftRowView.swift:367`, `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:934`
- **Código Web:** `webapp/src/client/app/BandejaDetalle.tsx:211`, `webapp/src/client/app/BandejaDetalle.tsx:262`

### La web no enseña la pantalla de guardado (BAN-31, baja)

- **En el iPhone:** Pantalla de éxito con «Editar», «Guardar el siguiente» y «Ver en registros».
- **En la web:** Un aviso corto y pasa al siguiente.
- **Arreglo:** En la web: añadir «Ver registro» al aviso.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxDraftEditSheet.swift:1803`
- **Código Web:** `webapp/src/client/app/BandejaDetalle.tsx:402`

### La Bandeja vacía de la web no invita a conectar tu IA (BAN-33, baja)

- **En el iPhone:** Tarjeta «Conecta tu IA» con Claude, ChatGPT o Grok.
- **En la web:** No aparece.
- **Arreglo:** En la web: la misma tarjeta, junto con la pantalla de conexiones.
- **Nota:** Va con BAN-51.
- **Código iPhone:** `Yala/App/Views/Inbox/InboxView.swift:1332`
- **Código Web:** `webapp/src/client/app/Bandeja.tsx:347`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-877)

- **BAN-28:** la pantalla se llama «Bandeja» en la app y en la web (en español; los demás idiomas ya coincidían), y el texto de vacío es el mismo en los dos y nombra el correo, en los 16 idiomas.
- **BAN-29:** la confianza solo sale cuando es baja (menos del 70 %), y lo que llegó aparece al tocar el origen.
- **BAN-31:** tras guardar, «Ver registro».
- **BAN-33:** tarjeta «Apunta desde tu IA» con la Bandeja vacía, y los pasos para Claude, ChatGPT y Grok. La pantalla completa es BAN-51, de otra sesión.

Pruebas: `webapp/test/paridad3-bandeja/`. Capturas: `capturas/2026-12-30-paridad3-bandeja/`.
