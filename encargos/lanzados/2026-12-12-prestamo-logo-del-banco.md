Yala
# Préstamo: logo del banco, de un catálogo o subido por ti
card: YAL-395
toca: Yala/App/Logic/MerchantLogos/MerchantCatalog.swift, Yala/App/Logic/MerchantLogos/MerchantCatalog.json, Yala/App/Logic/MerchantLogos/MerchantLogos.xcassets/, Yala/App/Logic/BancoLogo/, Yala/App/Views/Planning/BancoLogo/, Yala/Models/ScheduledPayment.swift, YalaTests/BancoLogo/, tickets/backlog/2026-12-11-prestamo-como-recurrente.md, tickets/done/2026-12-11-prestamo-logo-del-banco.md, Yala/Utils/L10n+BancoLogo.swift, Yala/Resources/*.lproj/Localizable.strings
cierre: cierra-sola
esfuerzo: high

## Qué hacer (pedido de Jürgen del 11-dic)
- El préstamo guarda un logo de banco: elegido de un catálogo o una imagen que suba el usuario. Yala ya tiene un catálogo de logos de comercios (`MerchantCatalog`, con unos 40 bancos); amplíalo con bancos (Perú y Latinoamérica primero, y los grandes del mundo), con licencias y fuentes anotadas. Si el campo nuevo toca el modelo sincronizado, que sea aditivo y opcional, y anota si requiere esquema de iCloud (solo Development; nada a producción).
- Componente de elegir o subir logo en `Yala/App/Views/Planning/BancoLogo/` y lógica en `Yala/App/Logic/BancoLogo/`, con tests. Sin logo, el ícono de siempre.
- Engánchalo a la fila, el formulario y la pantalla del préstamo solo si esas piezas ya están en `origin/2.4` al empezar, con cambios mínimos en esos archivos (anótalos). Lo que no esté, déjalo como continuación en el ticket; no esperes a otros PR.
- Al terminar, mueve el ticket de backlog a done como `tickets/done/2026-12-11-prestamo-logo-del-banco.md` (otro nombre) solo si las cuatro piezas quedaron hechas; si no, actualiza el backlog con lo que falta.

## Contexto común
- Ticket con todo el detalle: `tickets/backlog/2026-12-11-prestamo-como-recurrente.md`. Maquetas aprobadas: `docs/propuestas/2026-12-11-prestamo-como-recurrente/index.html` (artifact https://claude.ai/artifact/GTgKNZA9Wdjk1EXHpGGhMB). Jürgen aprobó el 11-dic las opciones recomendadas (1A, 2A, 3A) y agregó: «más cariño de UI al formulario, que el asistente se adapte según si es préstamo para hacer las preguntas correctas, que tenga logo del banco si es posible (precargado de todo el mundo) o permita subir logo».
- El trabajo va en 4 piezas: fila en la lista, asistente y formulario, pantalla propia, y logo del banco. Esta es una de ellas: no hagas las otras. Si alguna pieza anterior ya está en `origin/2.4`, constrúyete encima; si no, no la esperes.
- No toques el backlog del ticket (lo cierra la pieza del logo). Deja tu nota de cierre en done con el nombre indicado abajo y enlaza tu card.
- Préstamos con personas (Compartido), ventas en cuotas y pagar una parte del capital quedan fuera.
- Si algo de diseño no está en las maquetas, decide lo más cuidado y coherente con el resto de Yala, y muéstralo en el artifact del cierre.

## Reglas
- Textos nuevos en `Yala/Utils/L10n+BancoLogo.swift` (como los otros L10n+ por lote, sin tocar `L10n.swift`) y sus claves en los Localizable.strings de todos los idiomas.- Base `origin/2.4`. Compila una vez y corre solo los tests filtrados de lo tuyo sin recompilar; lo pesado de pruebas va en la Max si estás ahí.
- Simulador con Yala Dev (`test@yala-app.pe`; no pidas ni busques su contraseña). Permiso para un segundo simulador. No uses el iPhone 14 ni el iPhone personal de Jürgen.
- Nadie contesta preguntas: elige lo recomendado y anótalo en «Decidido sin consultar». No inventes accesos ni credenciales.
- Revisión con la checklist de confiabilidad (cálculos financieros y formulario de pagos). Accesibilidad: VoiceOver y texto grande según el ticket.
- Commits y PR sin firma de IA. Rebasa una vez antes de abrir el PR, déjalo en auto-merge y cierra sin esperar el CI ni otros PR.
- Entregable visual: artifact de Claude con capturas antes y después (nunca Markdown ni PDF como entregable).
- Si pasas de 5 compactaciones, cierra con PR parcial y deja encargo de continuación.
- El cierre trae «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 (decidido por la sesión, 12-dic-2026; modo semi, sin preguntas vitales)

- **¿Qué piezas están en `origin/2.4`?** Fila (YAL-392) y asistente/formulario (YAL-393), sí; pantalla propia, no. ⇒ se
  engancha al formulario y al resumen del asistente; la fila ya pinta el logo sola; la pantalla queda como continuación y
  el ticket padre sigue en backlog.
- **¿Campo nuevo en el modelo?** No: `ScheduledPayment.brandLogoID` + `customLogoData` ya guardan el logo de cualquier
  pago y viajan en iCloud y en el Modo Nube. Sin esquema nuevo.
- **¿Dónde viven los bancos?** En `MerchantCatalog.json` (categoría `banks`) con `countries`, `source` y `license` por
  banco; logos bajados con `scripts/merchant_logos.py` y revisados a ojo.
- **¿Cómo se ordenan?** Región de la persona, Perú, Latinoamérica, mundo; nombres de país del sistema.
- **¿Qué se sugiere?** El banco del nombre o de la cuenta, sin guardarlo solo.
- **Revisión:** un revisor con la checklist, ítems elegidos a mano (el selector solo disparó el de pruebas).
