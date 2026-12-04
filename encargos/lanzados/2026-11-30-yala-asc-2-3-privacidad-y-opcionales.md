marketing
# Revisar App Privacy, privacidad, términos y notas de revisión de Yala contra la 2.3, y renovar los opcionales de la ficha
---
toca: ~/Claude/marketing/app-store/2-3/privacidad-y-opcionales/
esfuerzo: high
cierre: cierra-sola
---
Permiso: en la Max puedes usar un segundo simulador o el iPhone 14 por DeviceMCP. Repo Yala (~/Yala, rama origin/2.3) solo lectura: no cambies código, web ni App Store Connect; todo vuelve como propuesta para que Jürgen apruebe. Credenciales solo en 1Password, nunca en texto. Entregable como artifact visual de Claude; vídeos además como archivos sueltos. Card con cierre independiente (cierra-sola); termina con /cerrar-total si queda completo, si no checkpoint.

# Encargo: App Privacy, términos, notas de revisión y opcionales de la ficha 2.3
Slug: yala-asc-2-3-privacidad-y-opcionales · destino marketing · cierra-sola · termina con /cerrar-total

Pedido literal de Jürgen (30-nov 09:27 Lima): «También avísale a Frank revisar app privacy todos los términos y condiciones y notas para asegurar que vaya acorde con lo implementado en 2.3. Renovemos todo lo opcional, sin falta, excepto las A/B que aún no irán.»

Parte 1 · Cumplimiento (contrastar con el código de 2.3):
- App Privacy: datos nuevos (correo del banco, lo que llega desde las IA conectadas Claude/Grok/ChatGPT, compartir con una persona) y propuesta de etiquetas.
- Política de privacidad y términos y condiciones (web y en la app): qué cambiar para 2.3, en todos los idiomas publicados. Arreglar: es-ES sin URL de marketing; nl, pl, ja y zh-Hans apuntan a la privacidad en inglés.
- Notas para revisión: explicar cómo probar los conectores IA y el correo del banco; decidir si hace falta cuenta demo y prepararla (credenciales a 1Password, nunca en texto).

Parte 2 · Opcionales, todos renovados (sin A/B):
- Texto promocional nuevo para los 13 idiomas.
- Evento in-app «Lanzamiento Yala 2.3» (textos e imágenes; el de 2.2 vence el 12-dic).
- Página de producto personalizada «Conecta tu IA», y revisar las 3 existentes por si quedaron viejas.
- Videos de vista previa con lo nuevo, incluido iPad en los 7 idiomas que no lo tienen.
- NO tocar la prueba A/B «Capturas B · lo gratis primero».

Reglas: lenguaje simple, sin términos internos, sin claim de Yape, modo oscuro y marca. No cambiar nada en App Store Connect: todo queda listo para que Jürgen lo apruebe y después Dan lo cargue.

Entrega: artifact visual de Claude con cada cambio propuesto (antes y después), lo que necesita la decisión de Jürgen marcado claro. Digest en #yala.

Parte 3 · Validar la descripción y las novedades 2.3 contra el código (agregado 30-nov 09:42):
- Revisar línea por línea la descripción propuesta y las novedades aprobadas (es-MX) contra los .strings y el código de la rama 2.3: nombres de secciones y menús, qué es Pro y qué es gratis, rutas de activación. Ejemplo ya corregido: «Grupos» ahora es «Compartido» (Grupos y Personas).
- Señalar si el modo «Solo grupos» debería renombrarse en la app (hoy sigue con ese nombre en 2.3).
- Fuentes para la Parte 3: descripción propuesta en ~/Claude/lola-borradores/asc-2-3-descripcion-propuesta-es-MX.txt (aún en revisión de Jürgen). Novedades aprobadas (texto exacto): ~/Claude/lola-borradores/asc-2-3-novedades-aprobadas-es-MX.txt.

## Paso 0 (auto-contestado por la sesión, 30-nov)

- **Fuente de verdad:** `origin/2.3` del 30-nov y App Store Connect leído con `asc` en solo lectura. Nada se escribió en ASC, la web ni la app.
- **Cuenta demo:** no. Yala entra con Apple o Google; las notas explican cómo probar el correo del banco con un correo de ejemplo. Sin credenciales que guardar.
- **Vídeos:** corte nuevo en es y en. El inglés cubre los 7 idiomas que ya usan el vídeo en inglés en el iPhone (medido en el alemán). en-GB, pt-BR y pt-PT quedan para decisión de Jürgen. El iPad lleva la grabación del iPhone en el lienzo, como el de la 2.2.
- **Páginas personalizadas:** la nueva en los 13 idiomas; las 3 existentes, solo es-MX y en-US como están.
- **Conector en producción:** medido el 30-nov, `mcp.yala-app.pe` responde (OAuth 200, `/mcp` 401), aunque su guía diga «no desplegado».
- **Entrega:** artifact visual + `marketing/App Store/{opcionales,privacidad,review-notes}-2.3.md`.
