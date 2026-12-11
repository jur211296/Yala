# Barrido QA de 2.4, parte A (11-dic-2026)

**La subida puede seguir (parte A): sí**, porque no hay ningún `BLOQUEANTE:` ni hallazgo grave: el único hallazgo nuevo
es de gravedad baja. La subida tiene que medir antes tres condiciones que no son de la app: (1) los despliegues de Dan
(los dos servidores anuncian hoy versiones viejas); (2) el esquema de iCloud de producción, porque `scripts/asc-preflight.sh`
frena la subida sin él; (3) la versión del proyecto, que sigue en 2.3.1.

Sesión en la Max, 11:00–12:30 Lima. Código barrido: `origin/2.4` en `7f4e27054`, el merge de la vista Más. Parte B
(ventas en cuotas) queda fuera.

## Paso 0: qué código se barrió

- Todos los PR con base `2.4` desde el #1405 están mergeados y dentro de `origin/2.4`: el último es la vista Más
  ([#1435](https://github.com/jur211296/Yala/pull/1435)), y antes entró Metas ([#1434](https://github.com/jur211296/Yala/pull/1434)).
  El #1410 (nube, opción B) se cerró sin merge porque lo sustituyó el #1418 (opción C). No hay `BLOQUEANTE:`.
- El CI del push de ese merge está en verde: `tests`, `coverage-index` y `gateway`. Las pruebas de interfaz no corren en
  el push; su red es la nocturna y el gate de cada PR.
- Ventas en cuotas está fuera de esta parte. Su card apareció «in qa» durante el barrido y no se tocó.

## Despliegues pendientes de Dan (medidos hoy)

`/config` de los dos gateways responde `manifestVersion 14` y `groupsManifestVersion 4`, en staging y en producción.
El código de 2.4 espera el manifiesto personal v17 y el de grupos v5. Pendiente, según los cierres de cada PR:

| Qué | PR | Qué espera de Dan |
|---|---|---|
| Límite del presupuesto que sigue ingresos o gasto (lotes 2 y 4) | [#1423](https://github.com/jur211296/Yala/pull/1423), [#1429](https://github.com/jur211296/Yala/pull/1429) | DDL `g44_01` (v15) y campos `CD_Budget` en el esquema de iCloud de producción |
| Sugerencias de la IA para presupuestos (lote 3) | [#1424](https://github.com/jur211296/Yala/pull/1424) | Worker del gateway con `budgets.suggest`; hasta entonces la IA dice «aún no disponible» |
| Cuotas | [#1431](https://github.com/jur211296/Yala/pull/1431) | DDL `cuotas_2_4` (v16) y 7 campos en el esquema de iCloud de producción |
| Metas | [#1434](https://github.com/jur211296/Yala/pull/1434) | DDL `metas_2_4` (v17) y el tipo `CD_SavingsGoal` y sus campos en el esquema de iCloud de producción |
| Préstamos entre personas | [#1426](https://github.com/jur211296/Yala/pull/1426) | Columnas de préstamo en el servidor de Grupos (`prestamos_2_4_*`); sin ellas, en otro teléfono el préstamo se ve como un pago |
| Recordatorio de deuda con su fecha | [#1416](https://github.com/jur211296/Yala/pull/1416) | Migración `g43_01` y Worker de grupos v5 |
| Nube con dos teléfonos que se cruzan | [#1411](https://github.com/jur211296/Yala/pull/1411) | `g42_01` |
| Avisos: push de Grupos de noche, pago y presupuesto con Yala cerrada | [#1407](https://github.com/jur211296/Yala/pull/1407), [#1409](https://github.com/jur211296/Yala/pull/1409) | Gateway (push) |
| Recibos de comercios por correo | [#1401](https://github.com/jur211296/Yala/pull/1401) | Gateway |

El esquema de iCloud de producción tiene **13 entradas pendientes** en `PersonalCloudKitSchemaParityTests.pendingProductionDeploy`:
presupuestos, cuotas, préstamos del banco, depósitos y metas. Ninguno de estos pendientes es un hallazgo de la app.

## Lo probado, por área

| Área | Cómo | Resultado |
|---|---|---|
| Recorrido de la app entera | Conductor temporal (`ZZBarrido24ARecorridoUITests.swift.txt`), semilla `realista`, iPhone 17 Pro, tema por defecto en oscuro: Panel, Más, Planificación (Presupuestos, Planificados, Cuotas, Metas), Registros, Nuevo registro, Flujo de caja, Estadísticas, Bandeja, Ajustes › Cuentas, Compartido y Personas | Sin fallos de la app. Cifras que cuadran: Flujo, 11,719.62 − 8,248.22 = 3,471.40; Planificados, 60 + 18 + 45 + 10 + 90 + 180 = 403; Cuentas, 105,218.45 + 1,547 = 106,765.45; Compartido, «Te deben» S/ 500.81 como en 2.3.1 → hallazgo H1 |
| Vista Más nueva | Recorrido y `VistaMasUITests` (6) | 6/6 en verde. Dos accesos grandes y las secciones en filas; Cuotas y Metas viven como chips de Planificación, como en el diseño |
| Metas | `Metas24UITests` (2) y recorrido | 2/2 en verde. La 2.ª se colgó una vez (60 s por paso: degradación conocida del simulador) y pasó tras reiniciarlo |
| Cuotas (compras en cuotas y préstamos del banco) | `Cuotas24UITests` (4) | 4/4 en verde |
| Préstamos entre personas | `PrestamosPersonasUITests` (2) | 2/2 en verde |
| Asistentes, «Atrás» desde el resumen y pasar a transferencia | `LoteAsistentes24AsistenteUITests` (2) | 2/2 en verde |
| Menú rápido | `MenuRapidoArrastrarUITests` (2) | 2/2 en verde |
| Cerrar sesión sin iCloud que confirme | `SignOutProgressScreenUITests` | Verde en la Max en 120 s (en la Mini caía a los 180 s en 2.3.1) |
| Presupuestos con predicción | Recorrido | Cada presupuesto dice cómo cierra el mes. Comidas fuera: S/ 904 a día 11, «Cierran en ~S/ 2,640.68 · S/ 840.68 sobre lo planeado» de S/ 1,800 |
| Tamaños | iPhone SE (3.ª gen.) con texto XXL y tema Claro (`-userTheme 1`) | Bien; la frase de predicción salta de línea sin cortarse → hallazgo H1 en el SE |
| Idiomas | Panel, Estadísticas, Presupuestos, Planificados, Registros, Bandeja y Flujo de caja en en, ja y pt-BR | Sin cortes ni textos sin traducir; montos en la divisa de cada región |
| Accesibilidad | Auditoría del sistema en Nuevo registro, Presupuestos y Metas | Los avisos de siempre (contraste sobre vidrio, flechas de período pequeñas). «Nueva meta» vacía marca área de toque pequeña. Ninguno grave; VoiceOver no se conduce en el simulador |
| Fluidez | Tres vueltas Estadísticas → Planificación → Panel | Sin trabas ni degradación entre vueltas (4,4–4,8 s por pestaña con la espera de reposo de XCUITest; no sirve de cronómetro fino) |
| Compartido y grupos | Semilla `grupos` con sesión fingida | Bien. Con dos personas reales espera los despliegues de Dan |

### iPhone 14 · TestFlight 2.3.1 (5), cuenta real, solo lectura

El teléfono estaba con candado de la sesión de ventas en cuotas; se usó cuando quedó libre. Yala 2.3.1 (5) abre con la
cuenta real, carga el Panel con sus datos y la Bandeja tiene su aviso. **Datos de prueba creados en la cuenta real:
ninguno.** No se modificó ni se borró nada; solo se cerró la hoja «Qué probar» de TestFlight y el aviso «Nuevos
registros en tu bandeja» con «Más tarde». Lo nuevo de 2.4 no está en esa build: va en la lista de después de la subida.

### Dos dispositivos

No se pudo hacer de verdad. Compartido, préstamos entre dos personas, metas, cuotas y la nube con dos teléfonos
dependen de los despliegues de Dan, y en Yala Dev solo vale `test@yala-app.pe`, cuya contraseña la sesión no tiene. Lo
que el simulador monta con sesión fingida (Compartido y Personas) está en verde. El guion queda en `tanda.md`.

## Hallazgos

| # | Qué | Gravedad | Frena la subida | Desde | Card |
|---|---|---|---|---|---|
| H1 | Planificación: con cuatro chips, el chip elegido queda fuera de pantalla («Metas» en el 17 Pro); en el SE con texto XXL «Cuotas» y «Metas» ni asoman | baja | **no** | 2.4 (Cuotas y Metas sumaron el 3.º y el 4.º chip) | `tablero-planificacion-con-cuatro-chips-el-chip-e-0n6t` |

Capturas: `capturas/h1-metas-17pro.jpg` y `capturas/h1-metas-se-xxl.jpg`.

**Descartado en la misma sesión:** creí ver la frase de predicción cortada en el SE con texto XXL, pero salta a una
segunda línea que en la foto quedaba bajo la barra de pestañas. La card se creó y se cerró con esa nota
(`tablero-presupuestos-con-texto-xxl-en-el-iphone-sv7l`).

## Para la subida (no son hallazgos)

1. **Versión.** Ajustes dice «Versión 2.3.1 (Build 5)» y `MARKETING_VERSION` sigue en 2.3.1 en los 28 sitios. La
   sesión de subida la pasa a 2.4, como hizo 2.3.
2. **Esquema de iCloud de producción**: 13 entradas pendientes; `asc-preflight.sh` frena sin ellas.
3. **App IDs de la extensión de aprobar desde el aviso** (`…yala.NotificacionAprobar` y `…yala.dev.NotificacionAprobar`).
   Los crea la firma automática al archivar; si no, a mano antes de subir (PR [#1408](https://github.com/jur211296/Yala/pull/1408)).

## Humo en el iPhone 14 tras la subida (no bloquea)

Cinco minutos con la build 2.4 (1), en la cuenta real y sin crear nada:

1. Paga algo con Apple Pay con Yala cerrada: ¿aparece la tarjeta «Registramos tu gasto» en la pantalla de bloqueo?
   Si no, debe llegar la notificación de siempre.
2. Con el teléfono bloqueado, mantén pulsado el aviso de un pago automático: «Aprobar» pide Face ID.
3. Planificación: los cuatro chips están y abren su lista.

## Cards de 2.4 «in qa»

- **Pasaron a done (27)**, cada una con su comentario de evidencia. Detalle en `tanda.md`.
- **Siguen en qa (12)**: 6 esperan un despliegue de Dan, 1 una decisión de Jürgen, 5 no son de la app o no son de este
  barrido. Detalle en `tanda.md`.

## Tiempo de pruebas de interfaz

~49 min en total. El tope de 30 min se pasó por una prueba de Metas que se colgó 20 min por la degradación del
simulador. El bot aprobó 12 min más (opción A, sin iPad). **El iPad (Panel y Flujo de caja en ancho) queda pendiente.**
La suite completa no se corrió en local: no cabía en el tope; la cubre la nocturna. `YalaUITests/BarridoQA24/ParteA/`
queda vacía: el recorrido no fija ningún flujo determinista nuevo; el conductor queda aquí como `.txt`.
