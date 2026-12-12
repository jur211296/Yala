---
id: 2026-12-11-prestamo-logo-del-banco
status: done
priority: medium
area: planning
created: 2026-12-11
updated: 2026-12-12
source: Encargo «Préstamo: logo del banco, de un catálogo o subido por ti» (card YAL-395, https://linear.app/yala-pe/issue/YAL-395/prestamo-logo-del-banco-de-un-catalogo-o-subido-por-ti). Pieza 4 de 4 del ticket tickets/backlog/2026-12-11-prestamo-como-recurrente.md; pedido de Jürgen del 11-dic: «que tenga logo del banco si es posible (precargado de todo el mundo) o permita subir logo».
---
# Préstamo: logo del banco, de un catálogo o subido por ti

Card: [YAL-395](https://linear.app/yala-pe/issue/YAL-395/prestamo-logo-del-banco-de-un-catalogo-o-subido-por-ti).
Ticket padre: `tickets/backlog/2026-12-11-prestamo-como-recurrente.md`. **Sigue en backlog**: la pantalla propia del
préstamo (pieza 3) no estaba en `origin/2.4` al empezar, así que el ticket no se cierra; el padre dice lo que falta.

## Qué cambia para quien usa Yala

- **El préstamo tiene «Logo del banco»**: en el resumen del asistente («¿Lo creamos así?», bajo el nombre) y en el
  formulario con «Es un préstamo» encendida (la fila «Logo» pasa a llamarse así, con un icono de banco). Sin nada
  elegido dice «Elegir»; si el nombre ya nombra al banco («Préstamo BCP»), lo dice.
- **La hoja de elegir** agrupa los bancos por país: el de tu región primero, después Perú, el resto de Latinoamérica y
  el mundo, cada tramo por nombre. Arriba, «Sugerido» (el banco que nombra el préstamo o, si no, el de su cuenta: «BCP
  Soles» → BCP), «Usar una foto» (tu propio logo, con el ajuste de siempre) y «Sin logo» (el icono de siempre). El
  buscador encuentra el banco por su nombre o sus formas de escribirlo, sin tildes, y dice en qué países presta; si lo
  escrito es otro comercio (una tienda que financia, una app), sale aparte en «Otros comercios».
- **El logo elegido se ve en Planificados** como el de cualquier pago (la fila, la línea de tiempo y el calendario), y
  en el formulario al editar. Sin logo, el icono de siempre.
- **El catálogo suma 141 bancos**: 196 en total, 153 con logo. Perú (cajas, financieras, cooperativas, MiVivienda),
  México (Infonavit incluido), Colombia, Chile, Argentina, Ecuador, Bolivia, Brasil, Uruguay, Paraguay, Venezuela,
  Centroamérica y el Caribe, Estados Unidos, Canadá, Europa, Asia y Oceanía. Las marcas que prestan en varios países
  (BBVA, Santander, Scotiabank, Itaú, Pichincha, Falabella…) salen en cada uno.

## Qué se tocó

- `Yala/App/Logic/MerchantLogos/MerchantCatalog.json` + `MerchantLogos.xcassets`: 141 bancos nuevos (105 logos de
  120 px, ~1 MB en el repo). Cada banco, nuevo o de antes, lleva `countries` y `license`; los que tienen logo, `source` (la URL de
  la que salió). La app solo lee `countries`.
- `MerchantCatalog.swift`: `Merchant.countries` (opcional en el JSON) y la nota de fuentes y licencias.
- `Yala/App/Logic/BancoLogo/BancoLogoCatalogo.swift` (nuevo): qué es un banco, orden de países, secciones, buscador,
  sugerido y el valor de la fila.
- `Yala/App/Views/Planning/BancoLogo/BancoLogoPickerSheet.swift` (nuevo): la hoja (molde `MerchantLogoPickerSheet`).
- `Yala/Utils/L10n+BancoLogo.swift` + 6 claves `bancologo.*` en los 16 `Localizable.strings`.
- **Enganches, mínimos, fuera de las carpetas propias**: `ScheduledPaymentEditorView.logoRow` (con préstamo: rótulo,
  icono, valor y la hoja de bancos; sin préstamo, igual que antes) y `AsistentePasosPrestamo.resumen` (la fila
  `asistente_pago_resumen_banco` y su hoja). El guardado no cambia: el creador del asistente y el formulario ya
  guardaban `brandLogoID` y `customLogoData`.
- **Modelo sin cambios**: el préstamo usa los campos de logo que ya tiene todo pago planificado. No hay campo nuevo ni
  esquema de iCloud que subir. Una versión vieja que reciba un id de banco nuevo no lo encuentra y pinta el automático
  por el nombre (`PaymentLogoResolver`), o el icono.

## Licencias y fuentes

Los logos son marcas registradas de cada banco. Yala los usa para nombrar al banco junto al préstamo de la persona
(uso nominativo), sin deformarlos ni recolorearlos (regla del 17-nov-2026). Salen del icono que publica la web oficial
de cada banco (`apple-touch-icon` o el icono que declara su portada), del icono público de su app en el App Store, o
del servicio de iconos de Google para su dominio, por ese orden (`scripts/merchant_logos.py`); la URL exacta queda en
`source`. Se revisaron a ojo en una hoja de contactos y se descartaron 11 que no eran el logo del banco o salían mal
(un banner de «Beneficios», un torneo de rugby, una app con «NEW», un dominio que hoy sirve el icono de una casa de
apuestas, dos en blanco, uno borroso…): esos bancos salen con su inicial sobre color.

## Pruebas

- `YalaTests/BancoLogo/BancoLogoCatalogoTests` (13 casos): catálogo amplio, países ISO, fuente y licencia por banco,
  orden de países (con y sin región), un banco en varios países, sugerido, buscador, valor de la fila, la lista pinta
  el banco elegido, la foto entra por `PhotoIntake`, cableado del formulario y del asistente, textos en 16 idiomas.
- `YalaUITests/BancoLogo/BancoLogoUITests` (2 casos): asistente → «Logo del banco» → Perú → buscar → Interbank → crear
  → Planificados → editar con el logo guardado; formulario con «Es un préstamo» → «Logo del banco» → Chase.
- Gate: las dos variantes compilan sin avisos nuevos; unitarias 102 casos en 14 suites (las del catálogo, los logos de
  pagos, la foto, los textos y el préstamo); interfaz 15 clases del área, 38 casos verdes y 0 fallos (43 saltados por
  diseño); `BancoLogoUITests` verde 3 veces seguidas; los 38 pasos del job del CI en verde.
- Revisor con la checklist (ítems elegidos a mano: el selector solo disparó el de pruebas): 5 ítems, 1 hallazgo
  arreglado (no se podía volver a «Automático» cuando el banco del nombre era el sugerido) y, fuera de la checklist, el
  alias «ing» que casaba con «Ing. Martínez». Nada sin acuerdo.
- Capturas del antes y el después y el catálogo: https://claude.ai/artifact/Cy3NVZw1nnrBLq7qeY5JhA

## Saltado o asumido sin preguntar

- **El encargo pedía enganchar la fila, el formulario y la pantalla del préstamo.** La fila ya pinta el logo sin tocarla
  (usa `PagoLogoComercio`, como todo pago); el formulario y el resumen del asistente se engancharon; la pantalla propia no
  existe aún en `origin/2.4` y queda como continuación en el ticket padre.
- **Fuera del `toca:`, a propósito:** los enganches en `ScheduledPaymentEditorView.swift` y `AsistentePasosPrestamo.swift`
  (el encargo los permitía «con cambios mínimos»), `YalaUITests/BancoLogo/` (prueba de interfaz nueva, carpeta propia),
  `qa/coverage/scheduled-payment-brand-logos.json` (obligatorio al tocar `Yala/`) y la sección de decisiones de
  `tickets/backlog/2026-12-11-cuotas-en-la-tarjeta.md` (las decisiones de Jürgen del 11-dic que el encargo pedía
  incorporar).
- **El tope de 30 min de pruebas de interfaz se pasó con el gate**: capturas del antes y del después (~10 min) y las 17
  clases del gate (~30 min) más la repetición que pidió el revisor. Precedente: correr el gate completo tras el tope es
  menor (memoria de Frank).
- **Licencias:** no hay licencia que pedir a cada banco para mostrar su logo junto a su nombre; se anota el uso
  nominativo y la fuente, que es lo que el encargo pedía.

## Decidido sin consultar

- **Sin campo nuevo en el modelo.** `ScheduledPayment` ya guardaba `brandLogoID` y `customLogoData`; un campo «banco del
  préstamo» aparte habría pedido esquema de iCloud y duplicado lo mismo.
- **Bancos por país con el de tu región primero, y Perú siempre delante del resto.** Los nombres de los países salen del
  sistema en el idioma de la app: sin textos nuevos que traducir.
- **Las marcas que prestan en varios países son una sola entrada con varios países** (BBVA, Santander, Scotiabank, Itaú,
  Pichincha, Falabella…), no una por país: mismo logo, y elegirla en un país no cambia nada.
- **El sugerido no se guarda solo**: sale arriba de la hoja y se guarda si la persona lo toca. Guardarlo sin preguntar
  habría fijado el logo aunque luego cambiara la cuenta.
- **Sin nada elegido, la fila dice «Elegir»** (no «Ninguno») y la hoja no marca ninguna opción; «Automático» sale siempre
  que el nombre case con un banco, para poder volver a que el logo siga al nombre (hallazgo del revisor).
- **«ING» pasa a «ING Bank»**: con la clave «ing» suelta, un pago «Ing. Martínez – clases» pintaba el logo del banco
  (revisor). «Préstamo ING» ya no se sugiere solo; se encuentra con el buscador.
- **Se descartaron 11 logos a ojo** y no se buscaron en otras fuentes (Wikimedia y similares tienen licencias por logo
  que habría que revisar una a una).
- **El umbral de bancos con logo de la prueba es 75 %**, como el del catálogo entero (hoy 153 de 196, 78 %).

## Lección

- **Un dominio de banco puede servir hoy el icono de otra cosa**: `raiz.com.pe` devolvió el de una casa de apuestas, y
  otros, un banner de promociones o el logo de un torneo. El script baja «el icono más grande» sin mirar qué es: la hoja
  de contactos a ojo no es opcional.
- **Editar un fichero compilado mientras corre `pruebas-rapidas.sh compilar` invalida la huella**: la siguiente
  corrida recompila entera (12 min). Lo que no es código va a una carpeta aparte hasta que el build termine.
