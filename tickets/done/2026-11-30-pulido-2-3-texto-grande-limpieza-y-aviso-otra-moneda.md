---
id: 2026-11-30-pulido-2-3-texto-grande-limpieza-y-aviso-otra-moneda
status: done
priority: medium
area: "accesibilidad, panel, estadísticas, nuevo registro, presupuestos, bandeja, avisos"
created: 2026-11-30
updated: 2026-11-30
source: "encargo «Pulido 2.3: texto grande sin guiones ni cortes, limpieza chica y aviso sin duplicar con otra moneda» (30-nov-2026), hallazgos de los cierres del 29-nov"
---
# Pulido 2.3: texto grande sin guiones, limpieza chica y aviso sin duplicar con otra moneda

Seis puntos chicos de 2.3. Card del tablero: «Pulido 2.3: texto grande sin guiones, limpieza chica y aviso sin duplicar
con otra moneda». Medido en el iPhone SE (3.ª gen., iOS 27.2) con el texto al máximo (AX5) y en tema claro.
Capturas: `~/Claude/entregas/2026-11-30-pulido-2-3-texto-grande-limpieza-y-aviso-otra-moneda/evidencia/`.

## 1 · Palabras partidas con guion

- **Medido antes:** «Planifica-ción» (título de sección del Panel), «Presu-puest…» (cabecera de la tarjeta chica),
  y en los accesos al final de Estadísticas › Resumen «Distri-bución», «Tenden-cias», «Regis-tros» y «Presu-puestos».
- **La guía de primera visita de Tendencias no parte nada:** su título es «¿Cómo va tu dinero?». El «Tenden-cias» venía
  de los accesos de Resumen (`ResumenOpcionBViews.swift`, fuera del `toca:`; Jürgen autorizó tocarlo, opción A).
- **Hecho:** pieza común `TextoSinPartirPalabras` (`Panel/Components/`): si la palabra más larga cabe, el texto de
  siempre; si no, cada palabra entera en su línea, más pequeña. La usan la sección del Panel, la cabecera chica, el título
  de la guía y los accesos de Resumen (estos solo con texto de accesibilidad). A tamaño normal, igual.

## 2 · Hoja de fecha de Nuevo registro

- **Medido antes:** en fila, «H» y «An…» (cada atajo ~107 pt de ancho).
- **Hecho:** con texto de accesibilidad los tres atajos van uno debajo del otro, a todo lo ancho. Afirmado en XCUITest
  (el caso cae con el código viejo).

## 3 · Comentarios y aviso de compilación

- Comentarios del cupo del correo del banco al día (gratis y sin cupo desde el 29-nov) en `AvisoBancoIALogica.swift`
  (cabecera y `elegirCuenta`) y `BankEmailDraftService.swift` (dos sitios).
- `AccesoCompartidoTexto.swift` y `ComerciosEnComunTexto.swift` citan como molde `L10n.BandejaUnir`, que existe.
- `InsightsBudgetPlanningParityTests`: el `FilterCriteria()` por defecto pasa de la firma al cuerpo; el aviso
  «call to main actor-isolated initializer» desaparece y la prueba no cambia.

## 4 · Contraste de «Mensual» elegido en tema claro

| Dónde | Antes | Después |
|---|---|---|
| Píldora de tipo en Presupuestos | 18,81:1 | sin cambio |
| Menú del tipo, «Mensual» ✓ | 18,67:1 | sin cambio |
| Segmentado del formulario | 21,00:1 | sin cambio |
| Asistente «Nuevo presupuesto», «Mensual» elegido: título | 16,12:1 | sin cambio |
| Ídem, frase «Se renueva cada mes» | **3,09:1** | **5,67:1** |

El fallo estaba en `AsistenteOpcion` (`Shared/AsistenteCreacion/AsistenteCreacionPiezas.swift`, fuera del `toca:`;
Jürgen autorizó tocarlo): en tema claro, la frase de la opción elegida pasa al texto principal al 62 %. Sin elegir y en
oscuro, igual. Medido sobre la captura (píxeles de fondo y texto, fórmula WCAG).

## 5 · Privacidad y términos por idioma

Sin redirección hoy (curl, 30-nov): 200 directo en `/privacy`, `/terms` y `/en|de|fr|it|pt/…`; 404 en `ja`, `zh`, `nl`,
`pl`, `ko`… La app ya mandaba ja, zh-Hans, nl y pl al inglés. Sin cambio de comportamiento: el mapeo pasa a
`AppConstants.webLocalePath(forLocalization:)` y una prueba recorre los 16 idiomas del bundle contra las páginas que
existen.

| Idioma de la app | Abre | curl |
|---|---|---|
| es, es-419, es-AR, es-ES | `/privacy`, `/terms` | 200 |
| en, en-GB | `/en/…` | 200 |
| de · fr · it | `/de/…` · `/fr/…` · `/it/…` | 200 |
| pt, pt-BR, pt-PT | `/pt/…` | 200 |
| ja, zh-Hans, nl, pl | `/en/…` | 200 (sus páginas propias dan 404) |

## 6 · Aviso sin duplicar con otra moneda

La extensión ya usaba `InboxMatchLogic.decide` (la regla de la Bandeja) pero sin tasas: otra moneda nunca unía. Ahora la
app deja en el resumen del App Group las tasas EXACTAS de los días de los pendientes (`ResumenBandeja.tasas`, del mismo
`CurrencyConverter` que usa la Bandeja), y la extensión llama a la misma función con ellas. Sin la tasa del día, el aviso
sale aparte. Pruebas: tasa exacta igual y ≤1 % → un aviso; >1 %, tasa aproximada, sin tasa u otro día → dos; paridad con
la Bandeja; un resumen viejo sin tabla se sigue leyendo.

## Pruebas

- Unit: 55 casos en 10 suites (las 4 nuevas y las vecinas de Notificación sin duplicar y paridad).
- Interfaz: `PulidoTextoGrandeLimpiezaOtraMoneda23UITests`, 5 casos verdes.

## Encontrado y no tocado

- En la tarjeta chica de Presupuestos con AX5, el nombre de la categoría se parte («Movili-dad»): vive en el widget, no
  en la cabecera.
- Con AX5 en el Panel, el eje de la gráfica de saldo pisa sus fechas («1 nov» y «30 nov»).
- La frase de las opciones NO elegidas del asistente mide 3,44:1 sobre blanco (el gris secundario del sistema).
