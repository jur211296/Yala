# Barrido de QA de la 2.3 antes de la build 13 — 29-nov-2026

Sobre `2.3` en el merge del repintado del SE (29-nov, 22:27). Mini, simulador **iPhone SE (3.ª gen.)** con iOS 27.2,
sesión nocturna. La build 12 se archivó sobre el merge de la sesión de CI y build 12 (28-nov, 05:04); el alcance son los
**21 PR mergeados después** (20 con código y uno solo de propuestas de diseño).

**Principio:** probar lo menos posible. Casi todos los PR traen su prueba de interfaz del flujo y la corrieron en su gate,
así que se cierran por el filtro 4 (test del flujo completo). En el simulador se probó solo lo que ninguna prueba miraba.

## Lo que se probó

| Qué | Dónde | Resultado |
|---|---|---|
| **Compartido en una cuenta gratis** (prueba nueva, 3 casos): «Dividir una boleta» desde Compartido con foto, nombres, dictado, reparto y resultado; el botón «Compartido» de Nuevo registro con la hoja Grupo \| Persona y el formulario compartido; y un caso de control que exige que la foto personal de Registros sí pida Pro | iPhone SE, tema oscuro | **3/3 verde.** Nada de Compartido pide Pro. El control confirma que la cuenta era gratis de verdad |
| Dividir una boleta «Personalizado y voz» (4 casos: propina en % y servicio fijo, propina dicha, dictado, scroll de la revisión) | iPhone SE | **4/4 verde.** El teclado del SE no tapa nada que la prueba necesite |
| Nuevo registro con el teclado abierto en el SE (`NuevoRegistroQuietoSEUITests`) | iPhone SE | **1/1 verde** |
| Lo mismo de Compartido con texto grande (AX XL), solo para capturas | iPhone SE | Hoja y formulario compartido: verde. Dividir una boleta: la prueba no desplaza hasta los botones que quedan bajo el pliegue (2 intentos, no son timeouts). No es un fallo de la app: con texto grande hay que desplazarse |
| Por código: ningún candado Pro en `Views/Groups`, `Views/Compartido` y `Views/DividirBoleta`; el gateway cobra la foto, la voz y el texto de recibos al cupo diario de recibos (5 en Free, 50 en Pro), sin prueba gratis que se agote | código | Cumple la decisión «Todo en Compartido es gratis» (29-nov). Tras 5 recibos al día, a Free se le ofrece Pro para seguir: es cupo, no candado |

Tiempo de pruebas de interfaz: ~10 min de los 30 del tope. La suite completa es la corrida de CI despachada sobre la
misma punta de `2.3` (ver el ticket).

## Hallazgos

1. **Pregunta de producto, no bloquea:** en una cuenta gratis, la foto de Registros pide Pro antes de abrir su hoja, y la
   entrada a «Dividir una boleta» que vive en esa hoja no se ve. Por Compartido sí abre gratis. Card para Jürgen
   (versión 2.4): A, se queda; B, la oferta de Pro suma un botón a Dividir una boleta.
2. **Ya sabido, sigue igual que en la build 12:** el gateway de producción habla el contrato de Grupos v3 y la app el v4
   (medido en `/config`: producción `groupsManifestVersion 3`, staging 4). La app negocia v3, así que no se rompe la
   sincronización, pero crear una persona o invitarla con su enlace no funciona en TestFlight hasta desplegar. Las notas de
   la build 12 ya lo avisaban; las de la 13 tienen que repetirlo.
3. **PR abiertos contra 2.3 al empezar** (no entran en este barrido): estabilidad de pruebas y gate (auto-merge, CI en
   curso), resumen con aproximados (en conflicto con 2.3) y robustez de avisos y correo (auto-merge; su card dice que no
   compilaba mezclado con 2.3). Los dos primeros son dependencias declaradas del encargo.

## Destino de cada PR

| PR | Qué cambia | Destino | Motivo y evidencia |
|---|---|---|---|
| Aviso del banco por push y la IA propone categoría y cuenta | Push al llegar el correo; borrador con categoría y cuenta | **iPhone de Jürgen** (montaje A) | Push con APNs de producción: el simulador no lo monta. `AvisoBancoPushUITests` cubre la parte de la app |
| Lote 4: crear grupo sin alta a medias, eco de Grupos, telemetría, PDF con techo | Robustez | done | Fallos inyectados y carreras con pruebas unitarias (filtro 2) |
| Arreglos 1 de 3: Vaciar datos limpia «Pagos que se repiten», aviso del día 1, «Esto leí» con texto grande | Datos y avisos | done | Pruebas unitarias y `EstoLeiTextoGrandeUITests` (filtros 1 y 4) |
| Arreglos 2 de 3: Flujo de caja con textos y texto grande | Textos y tamaños | done | Accesibilidad y tamaños (filtro 1); `ArreglosFinde23FlujoUITests` |
| Eficiencia 9: nota de salud por tramos, curva y widgets por etapas | Fluidez | done | Pruebas unitarias del cableado; medición del iPhone 14 de Eficiencia 8 |
| Lote 5: Estadísticas con pocos datos, deshacer «Apuntar», aviso de fin de prueba, «Pagos que se repiten» en Ajustes | Producto decidido | done | `Finde23ProductoDecididoUITests` (filtro 4) |
| Pulido: tarjeta de Presupuestos, saludo con texto grande, cursor del monto | Pulido | done | `Finde23PulidoUITests` (filtros 1 y 4) |
| Avisos a 14 y 30 días, «Vaciar datos» y el correo, cuenta larga | Avisos y datos | done | Pruebas unitarias y `CuentaLargaTextoGrandeUITests` |
| Propuestas del calendario de Pagos planificados | Solo diseño | no aplica | Sin código |
| Texto grande en Tendencias y Flujo, filtro de categorías, aviso de ejemplo traducido | Tamaños | done | Filtro 1; `TextosGrandesRegresionUITests` |
| Cuenta y gateway: rechazar sin expulsar, cancelar Apple, revocar Google, correo con reintento | Cuenta | done | Pruebas unitarias y recorrido real en staging (9/9). Cancelar Apple solo cambia un registro de error: no es grave (filtro doble) |
| Cambio de período sin datos viejos | Panel | done | Cuatro pruebas de interfaz propias |
| Idioma en Siri y Buscar, pie de «Tu Yala», tutoriales, Gmail, esqueleto del Panel | Textos | done | `ArreglosFinde23TextosUITests`; Gmail ya medido en el iPhone 14 por esa sesión |
| Notificaciones: un gasto, un aviso | Avisos | **iPhone de Jürgen** (montaje A) | Necesita un push real; va en el mismo montaje que el aviso del banco |
| Compartido estándar: un botón y la hoja Grupo \| Persona | Compartido | done | `CompartidoEstandarUITests` y, gratis, `CompartidoGratisSinProUITests` (este barrido) |
| Correo del banco gratis y sin cupo, y el Pro de TestFlight | Correo | **iPhone de Jürgen** (montaje A) | Su bug fue en TestFlight con su cuenta: se cierra con el correo real en la build 13 |
| Calendario de Pagos planificados, opción A | Planificación | done | `CalendarioPagosOpcionAUITests`; el diseño lo eligió Jürgen |
| Texto grande en el Panel y Nuevo registro | Tamaños | done | Filtro 1; `TextosGrandesPanelYRegistroUITests` |
| Pulido chico: Compartido en la lista de varios, textos de Grupo, chip, Ver menos, foto en el SE | Pulido | done | `PulidoUIChico23UITests` |
| Dividir una boleta: «Personalizado», dictado y propinas | Compartido | done salvo el micrófono real → **iPhone de Jürgen** (montaje B) | 4/4 en el SE (este barrido). El dictado con voz real pide el teléfono |
| Bandeja y otra moneda, Estadísticas sin recálculos, el SE | Bandeja | done | `NuevoRegistroQuietoSEUITests` 1/1 en el SE (este barrido) |

## Lo que se queda para el iPhone de Jürgen

Ver `tanda.md` en esta carpeta.

| Qué | Qué del filtro doble lo retiene |
|---|---|
| Correo del banco en TestFlight: push, un solo aviso, IA sin Pro | Grave: es la función nueva principal de 2.3 y su bug del 29-nov fue en TestFlight. No simulable: push con APNs de producción y su correo real |
| Dictado de «Dividir una boleta» | No simulable: micrófono real y transcripción real. Gravedad baja (se puede escribir); va porque el encargo lo pidió, y no bloquea |

## Capturas

Artifact del barrido (público): https://claude.ai/artifact/VebAn5WjSisRP3S2AVmTUA


`~/Claude/entregas/2026-11-29-barrido-qa-2-3-build-13/evidencia/`: `se-oscuro-00…07` (control, Compartido, Dividir una
boleta y el formulario compartido en el SE, tema oscuro) y `se-texto-grande-02`, `06` y `07` (con texto AX XL).
