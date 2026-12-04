---
id: 2026-12-01-limpieza-brasil-pt-pt-y-barrido-completo-de-idiomas
status: done
area: "l10n, web, marketing"
created: 2026-12-01
updated: 2026-12-01
source: "encargo de Jürgen del 1-dic-2026 (8:11 y 8:12), armado con Lola"
card: tablero-barrido-de-idiomas-2-3-pt-pt-sin-brasil-ht5v
---

# Restos de Brasil en pt-PT, barrido completo de los 13 idiomas y portada y soporte propios en nl, pl, ja y zh-Hans

Jürgen preguntó por qué salían tantos pedidos sueltos de idiomas. Este encargo los junta: los cuatro restos de Brasil
que había visto en pt-PT (avisos, guía de Outlook, flujo de caja, política de privacidad), un barrido de la app, la web
y la ficha 2.3 en los 13 idiomas de la ficha, y la portada y el soporte que faltaban en nl, pl, ja y zh-Hans.

## Hecho cuando

Los cuatro puntos de pt-PT resueltos o evaluados con su riesgo; una lista única por idioma de todo lo encontrado; las
ocho URLs de portada y soporte y las dos legales de pt-PT en 200; una prueba que falla si vuelven las palabras
corregidas.

## Resolución (2026-12-01)

- **App (`Yala/Resources`, 16 idiomas):** pt-PT sin portugués de Brasil y con el «tu» de la app (avisos de fin del
  día y de almuerzo, guía de correos del banco, «Pesquisar um pagamento», Dividir uma conta, Saúde financeira,
  logótipo próprio, oferta Pro, importar de Splitwise, avisos del banco); en-GB con ortografía británica; en-US,
  es-ES, es-419 y es-AR sin palabras de otra variante; fr con «tu» en 41 textos nuevos de la 2.3; concordancias en
  de, fr, it, nl y pl; el aviso de Yala web ya no habla de «la nube de Yala» en ningún idioma (decisión 51).
- **Widget (`YalaWidgets/Resources`), autorizado aparte:** pt-PT sin portugués de Brasil y en-GB «Uncategorised».
- **Prueba:** `YalaTests/IdiomasSinMezclas/IdiomasSinMezclasTests.swift` lee los catálogos fuente de la app y del
  widget y falla si reaparecen las palabras de otra variante corregidas.
- **Web (PR contra `1.0`):** portada y soporte en `/nl/`, `/pl/`, `/ja/`, `/zh-Hans/`; privacidad y términos en
  portugués de Portugal en `/pt-pt/`. La guarda de proveedores de IA del gateway cuenta ahora once políticas.
- **Ficha 2.3:** pie de la descripción de pt-PT a `/pt-pt/`; lista exacta de URLs de Soporte, Marketing y Privacidad
  por idioma para Dan en `~/Claude/marketing/app-store/2-3/faltantes-carga/URLS-SOPORTE-MARKETING-PRIVACIDAD.md`.

## Queda fuera (con su motivo en el informe del cierre)

- Avisos de fin del día y almuerzo: quien ya tenía el aviso guardado conserva el texto viejo hasta que
  `NotificationItem.collectDefaults` reconozca también el texto anterior (código Swift, para Frank).
- fr: unos 100 textos más con «vous» en asistentes, Dividir la cuenta, oferta Pro y widget; de: posibles «Sie».
- Términos de uso en pt-BR y pt-PT más cortos que el español (falta el fuero de Lima, entre otros): decisión legal.
- Nombre del asistente según idioma (Yala AI, Yala KI, Yala IA): decisión de marca.
