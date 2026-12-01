---
id: 2026-12-01-pt-pt-sin-brasilismos-y-detalles-de-paginas-legales
status: done
area: "l10n, web, marketing"
created: 2026-12-01
updated: 2026-12-01
card: tablero-pt-pt-sin-palabras-de-brasil-en-la-app-y-1p1l
source: "encargo de Jürgen del 1-dic-2026, armado con Lola"
---

# El portugués de Portugal de la app sin palabras de Brasil, y la flecha y la meta descripción de las páginas legales

El pt-PT de la app había salido de regenerar pt-BR y le quedaban palabras y giros de Brasil: «Roupas & calçados»,
«Manutenção & reparos», «Shows & eventos», «Sua parte», «registrar», gerundios («Importando…»), «Tags», «Buscar»,
«Porcentagem», «café da manhã»… En la web, el enlace «volver al inicio» de privacidad y términos enseñaba dos
flechas, y la meta descripción de esas páginas salía en español en todos los idiomas.

## Hecho cuando

pt-PT sin esas formas, con una prueba que falla si vuelven, en `2.3`; la flecha única y la meta descripción de cada
idioma, verificadas en producción con `curl`.

## Resolución (2026-12-01)

- **App, `Yala/Resources/pt-PT.lproj/Localizable.strings`:** 73 cadenas a la forma europea. Subcategorías
  (roupa e calçado, reparações, espetáculos, jogos, entregas ao domicílio, seguro de habitação, empregados domésticos,
  prendas), posesivo con artículo («a tua parte», «o meu plano»), «registar», «a + infinitivo» en vez de gerundio,
  «etiquetas», «subscrições», «pesquisar», «percentagem», «predefinido», «a app», «conta à ordem», «descarregar»,
  «pequeno-almoço», «comida de cão». Las palabras clave de subcategoría (`subcategory.words.*`) también, sin quitar
  las que ya casaban. Claves y marcadores (`%@`, `%d`, `${amount}`) sin cambios.
- **No se tocaron, a propósito:** `devseed.*` y `uitestDemo.*` (las buscan pruebas y capturas), `shortcut.siri*`
  (tienen que casar con Atajos) y `notifications.lunchTime.text` / `endOfDay.text`, que la app reconoce por su texto
  para saber si el aviso es el de serie (`qa/l10n-review/claves-protegidas.txt`). Cambiarlas pide código.
- **Prueba:** `YalaTests/PtPtSinBrasilismos/PtPtSinBrasilismosTests.swift`, tres casos: ninguna de las formas
  corregidas vuelve fuera de las claves protegidas, las subcategorías conservan la forma europea, y los textos que
  citan otra cadena («Dividir a tua parte», «Pesquisar», «As tuas finanças») siguen citándola.
- **Web, sobre `1.0`:** sin el «←» del texto de volver (el icono ya es la flecha) en los diez idiomas, y
  `privacyMetaDescription` / `termsMetaDescription` por idioma, de 160 caracteres o menos, dentro de `legalKeys`
  para que el build falle si falta una. El Layout, sin descripción propia, usa la de la portada del idioma.
- La ficha pt-PT de la App Store no usa ninguna de las cadenas cambiadas: no necesita cambios.

## Pendiente

- `notifications.lunchTime.text` («O que você comeu?») y `notifications.endOfDay.text` («Como foi seu dia?…») siguen
  en forma de Brasil: corregirlas pide añadir el texto viejo como reconocido en `NotificationItem.collectDefaults`.
- Otras tablas de pt-PT fuera de este encargo: `CorreosBancoGuia.strings` (la guía de Outlook en forma de Brasil:
  «seção», «cole seu endereço», «Salvar») y `FlujoDetalleLinea.strings` («Buscar um pagamento»).
- `shortcut.siriNatural.error.parsingFailed` y `bodyOffline` / `success.offline` aún tratan de «você» («Tente»,
  «Complete»); están en la lista de descartadas de la revisión de traducciones.

## Decisiones de Jürgen del 1-dic (07:29) que acompañan a este encargo

- Dan recarga en App Store Connect, como borrador, las descripciones de los 11 idiomas con el pie nuevo y pone las
  URLs de privacidad propias de nl, pl, ja y zh-Hans de Yala 2.3. Es un paso de Dan fuera del repo; los textos ya
  estaban listos del encargo de las páginas legales.
- Dan sube a App Store Connect los vídeos nuevos de vista previa de 2.3: el de inglés para en-US, de, fr, it, nl, pl,
  ja y zh-Hans, y el de respaldo de pt-PT hasta que la build traiga la corrección. También fuera del repo.
- Frank encola en marketing esta corrección (pt-PT de la app, flecha doble y meta descripción por idioma): es este
  encargo, cumplido.
