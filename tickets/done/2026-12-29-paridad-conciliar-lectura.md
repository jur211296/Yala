---
id: 2026-12-29-paridad-conciliar-lectura
status: done
priority: medium
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Conciliador.tsx
  - webapp/src/client/app/estadoDeCuentaPdf.ts
  - webapp/src/client/i18n/areas/conciliador.ts
  - webapp/src/worker/conciliador.ts
---
# Paridad app y web: Conciliar: fotos y archivos con contraseña

**Qué gana la persona.** Acepta fotos, PDF escaneados y con contraseña.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-conciliar-lectura`: ahí está cada diferencia con su captura.

## Arreglos

### La web no acepta fotos ni PDF escaneados (CTA-09, media)

- **En el iPhone:** Acepta un PDF o hasta 10 fotos o capturas y los lee con IA.
- **En la web:** Solo un PDF con texto. Un escaneado se rechaza y se pide pegar el texto o usar el iPhone.
- **Arreglo:** Aceptar imágenes y escaneados con la lectura con IA que la web ya usa al capturar, con su permiso y su límite.
- **Nota:** Ninguno de los dos acepta Excel ni CSV en el conciliador.
- **Código iPhone:** `Yala/App/Views/Accounts/Conciliador/ConciliadorAjustesView.swift:49`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:347`, `webapp/src/client/i18n/areas/conciliador.ts:30`

### Un PDF con contraseña no se puede abrir en la web (CTA-10, media)

- **En el iPhone:** Pide la contraseña y lo abre.
- **En la web:** Dice que tiene contraseña y que no se puede leer ahí; ofrece pegar el texto.
- **Ejemplo, y prueba de cierre:** Los estados de cuenta que protege el banco no se pueden usar tal cual en la web.
- **Arreglo:** Descifrar el PDF en el navegador con la contraseña que escribe la persona.
- **Código iPhone:** `Yala/App/Logic/Conciliador/ConciliadorModelo.swift:160`
- **Código Web:** `webapp/src/client/app/estadoDeCuentaPdf.ts:298`, `webapp/src/client/i18n/areas/conciliador.ts:29`

### El máximo de páginas y la explicación de privacidad son distintos (CTA-17, baja)

- **En el iPhone:** «Hasta 10 páginas» y lectura con IA.
- **En la web:** «Hasta 60 páginas» y el PDF se lee en el navegador, sin IA.
- **Arreglo:** No hace falta igualarlo: es consecuencia de leer sin IA. Dejarlo decidido.
- **Código iPhone:** `Yala/App/Views/Accounts/Conciliador/ConciliadorAjustesView.swift:47`, `Yala/Resources/es.lproj/Localizable.strings:10562`
- **Código Web:** `webapp/src/client/app/estadoDeCuentaPdf.ts:26`, `webapp/src/client/i18n/areas/conciliador.ts:20`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-30 (YAL-868). Pruebas en `webapp/test/paridad3-conciliar/pdf.test.ts` y `lectura.test.ts`.

- **CTA-09** Conciliar acepta hasta 10 fotos o capturas y PDF escaneados. Los lee la IA con el permiso de la cuenta y el mismo límite gratis que el iPhone. Si una página no se lee, lo dice antes de comparar y deja volver a leer solo esa. Ni Excel ni CSV, como en el iPhone.
- **CTA-10** Un PDF con contraseña se abre en el navegador con la que escribe la persona. Ni el archivo ni la contraseña se envían.
- **CTA-17** Decidido: no se iguala. Un PDF con texto se lee en el navegador, hasta 60 páginas; las fotos y los escaneados los lee la IA, hasta 10. La explicación de privacidad de la web dice las dos cosas.
- Falta para que funcione: desplegar el gateway antes que la web.
