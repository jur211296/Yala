# Seguridad en Yala

## Cómo reportar un problema

Escribe a **[admin@yala-app.pe](mailto:admin@yala-app.pe)** con el asunto «Seguridad». No abras un issue ni un PR: este
repositorio es público y el fallo quedaría a la vista antes del arreglo.

Cuéntanos:

- dónde está: la app (con su versión y la de iOS), yala-app.pe, Yala web, el servidor o el conector para tu IA;
- los pasos para reproducirlo y qué consigue quien lo aproveche;
- si viste datos de otra persona. En ese caso para ahí, no los guardes y dínoslo.

Prueba solo con tu propia cuenta y tus propios datos, y sin saturar el servicio. No mandes contraseñas, tokens ni
información financiera real: con capturas tapadas basta.

*In English: email admin@yala-app.pe with the subject "Security". Please do not open a public issue.*

## Qué versiones se arreglan

La última publicada en la App Store y la que esté en pruebas en TestFlight. La web, el servidor y el conector tienen
una sola versión viva.

## Reglas vigentes

Cada regla vive en su sitio; aquí solo se enlaza.

| Tema | Dónde |
|---|---|
| Claves fuera del código y logs sin datos sensibles | [`CLAUDE.md`](CLAUDE.md), «Errores y unwraps» |
| Qué archivos de claves no se dejan commitear | [`qa/scripts/freno-claves.sh`](qa/scripts/freno-claves.sh) |
| Qué rutas del servidor exigen App Attest y cuáles no | [`.claude/rules/gateway-attest.md`](.claude/rules/gateway-attest.md) |
| De quién es cada dato al cambiar de cuenta, cerrar sesión o borrar | [`fronteras-de-cuenta.md`](.claude/rules/datos-y-nube/fronteras-de-cuenta.md) |
| Permisos de la base de datos que se miran en cada PR | [`REVIEW.md`](REVIEW.md), «Invariantes que más duelen» |
| Sesión y defensas de Yala web | [`webapp/README.md`](webapp/README.md), «Cómo funciona» |
| Qué puede leer y escribir la IA de una persona | [`mcp/README.md`](mcp/README.md) |
| Diseño del servidor que guarda las claves de los proveedores | [`DESIGN-secure-proxy-gateway.md`](docs/design/DESIGN-secure-proxy-gateway.md) |

## Auditorías

[`docs/audit/AUDIT-security.md`](docs/audit/AUDIT-security.md) es la foto del 14 de junio de 2026, antes de publicar la
2.0. No se actualiza: su hallazgo crítico, la clave de OpenAI dentro de la app, ya no está en el código (la app pasa por
el servidor). Antes de citar cualquier otro, compruébalo en el código de hoy.
