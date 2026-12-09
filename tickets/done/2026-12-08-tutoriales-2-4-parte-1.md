---
id: 2026-12-08-tutoriales-2-4-parte-1
status: done
priority: medium
area: onboarding
created: 2026-12-08
updated: 2026-12-08
source: Encargo «Tutoriales y guías 2.4 (parte 1 de 3)», sección «1. Biblioteca» del ticket 2026-12-07-maquetas-tutoriales-2-4. Cards tablero-tutoriales-y-guias-2-4-construir-el-dise-8hkj y tablero-redisenar-por-completo-los-tutoriales-y-pz9z
---
# Tutoriales 2.4, parte 1: la biblioteca «Aprende Yala»

## Qué cambia para la persona

- Ajustes › Tutoriales se llama «Aprende Yala»: barra «Lo esencial · N de 6», seis esenciales y nueve «Cuando lo
  necesites». Cada fila dice «Hazlo en tu app · N min» y su estado: «Hecho» solo cuando los datos lo prueban,
  «Esperando tu aviso» / «No llega nada» en el del correo, «Nuevo» en lo nuevo de 2.4 y «Pronto» en importar y Yala IA.
- Cada tutorial abre una historia de tres partes (la de Primeros pasos) y luego los pasos con el marco de las guías de
  Integraciones: «Salir» que guarda, «x de n», rayitas, Atrás, Siguiente y «¿Tienes problemas?». El último paso,
  «Ahora, hazlo en tu app», lleva a la pantalla real y pone encima la guía de foco con el nombre del tutorial y «Atrás».
  Solo felicita cuando los datos cambian.
- Correo del banco y Apple Pay abren su guía de Integraciones. A los 2 días sin aviso, el del correo enseña las tres
  causas habituales y la confirmación de Gmail (enlace, o código con «Copiar código» si un correo viejo lo trae).
- «Volver a ver las guías» al final: las guías de cada pantalla vuelven a salir una vez.
- Ningún vídeo ni captura: los tutoriales enseñan la app instalada.

## Qué se tocó

- `Logic/Tutoriales24/` (catálogo, «hecho» por datos, pasos, textos, «Volver a ver»), `Views/Tutoriales24/` (historia,
  pasos, último paso, correo que no llega, «¿Tienes problemas?»), `TutorialsListView`.
- `Tips/PlaceGuide.swift` + `PlaceGuideOverlay.swift`: guía `panelConfigure` (reusa los textos de «Arma tu Panel») y,
  solo desde un tutorial, el nombre y «x de n» arriba de la tarjeta y «Atrás» entre momentos de la misma pestaña.
- `IntegracionesGuia/IntegracionGuiaDibujoView.swift`: un parámetro opcional `simbolo` (aditivo; Integraciones no cambia).
- `Tutoriales24.strings` en los 16 idiomas.

## Pendiente fuera de esta parte

- Retirar los 38 `tutorial-*.mp4` del paquete en un cambio aparte, cuando se confirme que nadie los usa
  (`TutorialDetailView` y `TutorialCompletionView` ya no se abren desde la lista).
- Partes 2 (importar en la bienvenida) y 3 (guía «?» de Yala IA y segundo teléfono): sus filas dicen «Pronto».
- Web (Jhon): una página por tutorial; hoy «¿Tienes problemas?» lleva a la de su función o al índice de funciones.
