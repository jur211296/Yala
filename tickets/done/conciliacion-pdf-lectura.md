---
id: conciliacion-pdf-lectura
status: done
priority: high
area: "conciliador, importar, gateway de IA"
created: 2026-12-22
updated: 2026-12-22
card: YAL-707
source: "encargo 2026-12-22-conciliacion-pdf-lectura"
---

# Leer bien los PDF de conciliación

Al conciliar con un PDF de varias páginas, las páginas densas fallaban siempre con «La página N no se lee bien», aunque su
texto fuera digital: viajaban como foto y la app cortaba a los 20 s.

## Qué cambió para quien usa la app

- Una página con texto digital se lee por ese texto; una escaneada, por su imagen, como antes.
- Se leen hasta tres páginas a la vez y cada una tiene 90 s. La foto suelta sigue con 20 s.
- Si a una página se le acaba el tiempo, lo dice («La página 2 tardó demasiado en leerse. Intenta de nuevo.»). Si no se leyó
  ninguna por eso, el conciliador ofrece «Intentar de nuevo».

## Contrato con el gateway

Tarea nueva `statement.read` en `X-Yala-Task`, cubo `vision` (un uso por página), misma respuesta que `photo.read`. Acepta la
imagen, o solo texto si el mensaje de sistema es el del extractor de la foto (256 KB como mucho). Modelo de `photo.read`,
12 000 tokens de salida y un reintento. `photo.read` no cambia. Con un gateway sin desplegar, la app recibe un 400 por el
texto (que no gasta) y lee esa página por su imagen.

## Decisiones técnicas

- El texto no es `PDFPage.string` a secas: junta las columnas y un cargo sale igual que un abono. Las filas se reconstruyen
  por posición (`PDFPageImport.columnText`).
- Una página girada, con menos de tres filas con importe y palabras, o con una cifra sin sitio, va por imagen.

## Pendiente

- Desplegar `gateway/` a producción (Dan). Hasta entonces la lectura por texto no funciona en producción.
- Medir el acierto del modelo real leyendo texto: el benchmark de la sesión siguiente.
- «Empieza con tu último mes» comparte el lector, pero su pantalla sigue diciendo «no se lee bien» también cuando se acaba
  el tiempo: su flujo quedó fuera del encargo.
