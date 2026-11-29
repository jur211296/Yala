---
id: 2026-11-27-arreglos-finde-idioma-bienvenida-y-tutoriales
status: done
priority: high
area: "l10n, bienvenida, tutoriales, correo-banco, panel"
created: 2026-11-27
updated: 2026-11-28
source: "decisión de Jürgen del 27-nov (t2021u): arreglos de 2.3 en tres lotes; agregados t2028u–t2034u, t2043u/t2044u"
---

# Arreglos 2.3 (3 de 3): Yala en inglés, pie de la bienvenida con iCloud, tutoriales, barrido, Gmail y esqueleto

## Hecho

- **«Siri y Atajos» y la pestaña Buscar siguen el idioma de Yala.** La fila de Ajustes lee por `L10n`
  (`L10n.ArreglosFinde23.siriShortcutsRow`) y la pestaña de búsqueda lleva su título (`Tab(L10n.Tab.search, …, role: .search)`).
  La pantalla de Siri se queda con el idioma del teléfono a propósito: enseña frases que Siri entiende en su idioma.
- **Pie de «Tu Yala»**: sale del destino real de los datos (`StorageModePersistence.read() == .cloud`), no de la sesión del
  llavero, que sobrevive a desinstalar. El nombre de Google/Apple tampoco se propone con iCloud. No se suelta la sesión
  vieja: con iCloud puede ser la legítima de Grupos.
- **Tutoriales**: cuatro textos reescritos en los 16 idiomas con los botones de hoy («Crear cuenta», «···» › «Guardar como
  favorito», «Es una suscripción» en la primera pregunta, filtros por subcategoría/necesidad/etiqueta).
- **Barrido del iPhone 14**: (2) un solo permiso de Yala IA con cuenta en la nube (opción A de Jürgen, 28-nov): «Antes de
  empezar» suma el texto entero de «Yala IA con tu cuenta de Yala» y dice qué fila apaga solo esa parte; (3) el título del
  selector de moneda **ya estaba hecho** (commit del 25-nov, «Otra moneda»); (4) «Bandeja» en Tutoriales y en
  `accessibility.inbox`; (5) la migración de transferencias se marca hecha si no hay nada que mover. El punto (1)
  (onboarding viejo al activar la parte personal desde solo Grupos) queda para decidir: card de 2.4.
- **Grabación de Distribución**: busca la página por su contenedor y la leyenda por etiqueta.
- **Reenviar desde Gmail**: enlace con `?authuser=<correo>` (medido en el iPhone 14: `u/<correo>` da 404 y `u/0` abre la
  primera cuenta), campo para el correo de Gmail, pasos reescritos con los nombres reales (incluido el ajuste persistente
  de Safari «Usar versión de escritorio», sin el cual Gmail pierde la sección), salida «Ya la confirmé en Gmail» y paso
  hecho solo si llega un correo después de la confirmación.
- **Esqueleto del Panel**: una marca local (`PanelSkeletonMemory`, un `Bool`) recuerda si la última carga tenía cuentas o
  registros; con ella el Panel carga con la forma de un Panel con filas, sin el bloque de «Crea tu primera cuenta».

## Fuera

- Avisar si Yala recibe correos que no son del banco (reenvío de todo el correo): necesita el servidor, card de 2.4.
- Onboarding de 4 pasos al activar la parte personal desde solo Grupos: card de 2.4 (prioridad alta, decisión del 27-nov).

## Pruebas

`YalaTests/ArreglosFinde23Textos/` y `YalaUITests/ArreglosFinde23Textos/`.
