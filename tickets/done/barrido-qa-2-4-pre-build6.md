---
id: barrido-qa-2-4-pre-build6
status: done
priority: high
area: release
created: 2026-12-18
updated: 2026-12-18
card: YAL-611
source: encargo 2026-12-18-barrido-qa-2-4-pre-build6 (cadena de cierre de 2.4, paso 2 de 3)
---
# Barrido QA de 2.4 antes de la build 6

<!-- guion-check:inicio -->
> ✅ **Nada fuera:** los 16 de `tickets/qa/` y las cards «in qa» del tablero salen en el guion · comprobado el 2026-12-18 con `qa/scripts/guion-tanda-check.py`.
<!-- guion-check:fin -->

**La subida puede seguir: sí, después de un paso de Jürgen.** El barrido no encontró nada que frene la build 6:
las pruebas están en verde y lo único nuevo que apareció es un texto menor. Antes hay que desplegar a Production el
campo de iCloud de las cuotas adelantadas, `CD_installmentPrepaidCount` de `CD_TransactionItem`. Ese paso solo
se hace desde la consola de CloudKit, y mientras falte, `scripts/asc-preflight.sh` frena la subida. Está bien que
la frene: un build que escribe un campo que Production no tiene pierde ese registro entero sin avisar.

Sesión nocturna en la Mini, de 20:10 a 22:00 (Lima). Card YAL-611. Artifact visual (privado: la organización no permite
compartir con enlace): https://claude.ai/artifact/CCeqD3kGPEsLVt2XnZpMJx. Capturas en
`~/Claude/entregas/2026-12-18-barrido-qa-2-4-pre-build6/evidencia/`.

## Qué código se barrió

- **Árbol medido: `cca1f8b52`**, una integración local que no se subió. Es `origin/2.4` en `8cb7adad2` más los seis PR que
  seguían abiertos, mergeados encima sin conflicto: #1584 (`2a2ddb7c6`), #1588 (`a8b779407`), #1591 (`655b20378`),
  #1594 (`a0cae3485`), #1595 (`b251c70a9`) y #1596 (`807f44853`). Es lo que llevará la build 6.
- **Al cerrar**, cuatro de los seis ya estaban en 2.4 (`origin/2.4` = `4806576ac`): #1584, #1588, #1591 y #1594. Su código
  es idéntico al medido. #1595 y #1596 siguen con el CI en marcha y el auto-merge puesto, sin ningún rojo. Ninguno
  quedó fuera de la build 6.
- Publicada: **2.3.1** (App Store, 7-dic). Última de TestFlight: **2.4 (5)**, del 17-dic (`asc`).

## Los PR desde la build 5

36 PR en primera línea entre el merge de #1545 (`35a2d9e5d`) y `8cb7adad2`, más los seis de arriba.

| Área | PR |
|---|---|
| Cuotas: adelantar cuotas | #1594 (iOS, sync v19 y SQL), #1596 (web) |
| Conciliador de tarjetas | #1563 (motor), #1572 (pantallas), #1588 (textos de ciclo) |
| Bandeja | #1574 (ícono, avisos y deslizar), #1595 («Seleccionar todo» por pertenencia), #1592 (dos hallazgos de la revisión con IA) |
| Live Activity del correo del banco | #1558 (servidor), #1560 (app) |
| Avisos e isla | #1587 (avisos que llegan de la nube, monto de la isla por región, prueba del límite de tarjeta) |
| Grupos | #1555 (invitar por correo, envío apagado hasta configurarlo), #1585 (correo con la identidad de Yala) |
| Metas | #1586 (gastos desde metas: web, IA y conector), #1591 (ahorro hacia metas y necesidad puesta a mano) |
| Pulido | #1554 (chip de Planificación, signo de la hoja de la cuenta) |
| Web: escritura directa | #1561, #1562, #1565, #1566, #1567 |
| Web: Yala IA | #1568, #1569, #1570, #1571 |
| Web: paridad 1 a 9 | #1573, #1575, #1576, #1577, #1578, #1579, #1580, #1581, #1582, #1583 |
| Web: boleta y lote | #1589 (boleta dividida con reparto exacto), #1590 (conciliador 1 gratis al mes, saldo inicial) |
| Proceso y documentos | #1559, #1564, #1584, #1593, #1597 |

## Para la subida

1. **CloudKit (Jürgen, consola):** desplegar `CD_installmentPrepaidCount` (INT64, en `CD_TransactionItem`) a Production en
   `iCloud.com.jurgenschmidt.yala`. Medido con `cktool export-schema` a las 21:37: el campo **no está** en ninguno de los
   cuatro entornos, ni de `yala` ni de `yala.dev`, tampoco en Development. Se crea en Development en cuanto un Debug escribe
   una compra adelantada, o importando el `.ckdb` de desarrollo del repo. El paso a Production es de la consola. Guía:
   `docs/despliegue-cloudkit-2-2.md`. Después hay que vaciar `pendingProductionDeploy` en
   `PersonalCloudKitSchemaParityTests` y re-exportar los `*-production.ckdb`.
2. **Supabase y gateway: no frenan la app.** `web8_02_cuotas_adelanto.sql` y el Worker v19 siguen sin aplicar. La app con
   v19 solo manda `installment_prepaid_count` si el servidor anuncia v19 (`SyncCapability.cuotasAdelantoSince`,
   `EntityEmissionMap`, `DeltaEmitter`). Con el servidor de hoy, un adelanto se ve en ese iPhone y por iCloud, pero en
   Modo Nube no viaja a la web ni a otros dispositivos hasta el despliegue. El orden lo fija #1594: SQL primero, Worker
   después.
3. **Invitar a un grupo por correo** sale apagado hasta configurar el envío en el gateway. Probado en ese estado
   (`test_invitarPorCorreo_apagado_noSale`).

## Lo probado, por área

| Área | Cómo | Resultado |
|---|---|---|
| Unitarias | La suite entera, una vez, sobre el árbol medido (`build-for-testing` + `test-without-building`, iPhone 17 Pro) | **19.699 casos en 2.525 suites.** 23 rojos, todos falsos (ver abajo). Las 30 suites que los traían se repitieron desde una ruta real: **171 casos, en verde** |
| Interfaz | 11 clases de lo nuevo, en el iPhone 17 Pro | **44 casos en verde** en 25 min, 2 de captura saltados a propósito |
| Web | `npm run typecheck` y `npm test` de `webapp/` sobre el árbol medido | **1.935 pruebas en 64 ficheros, en verde**; typecheck limpio |
| Cuotas: adelantar | `AdelantoParcialUITests` (hoja, 1→2 cuotas, calendario con «Adelantada»); `AdelantoParcialLogicTests` y `AdelantoParcialServiceTests`; `webapp/test/cuotas.test.ts` | Bien. Las pruebas de Swift y de TypeScript son espejo: la misma laptop de S/ 6.399 en 12 cuotas, las mismas fechas y lo mismo esperado (quedan 8, nueva última el 5-sep-2027, S/ 33,34 al céntimo) |
| Conciliador de tarjetas | `ConciliadorTarjetaUITests` (ciclo, dos monedas, cuota ya registrada, registrar y volver a conciliar), `ConciliadorUITests` (5); capturas en claro y oscuro | Bien. Hallazgo H1 en el texto del cierre |
| Bandeja | `InboxCrudUITests` (10), `Avisos24UITests` (8), `InboxNotificationTapUITests` (4); «Seleccionar todo» con filtro en `BandejaSeleccionarTodoTests` y `RevisionIAHallazgosTests` | Bien |
| Live Activity del correo | Unitarias de `LiveActivityCorreoBanco/`; `MontoRegionTests` (paridad con el servidor) | Bien; la pantalla bloqueada real queda en la tanda |
| Avisos desde la nube | `AvisosDesdeNubeTests` (10) | Bien |
| Grupos: correo de invitación | `InvitarPorCorreoUITests` (3); el HTML generado con la plantilla real en es, en y pt-BR, claro y oscuro, a 390 px | Bien: el logo carga de yala-app.pe y nada se superpone |
| Metas | `Metas24UITests` (2), `Metas24/AhorroTransferencia` y `NecesidadManual` | Bien |
| Primera cuenta con doble toque | `RevisionIAHallazgosTests` | Bien |
| Pulido chico y límite de tarjeta | `PulidoChico24UITests` (4, con XXL), `LimiteTarjetaUITests` (2), `SoloGastosDecididasUITests` (3) | Bien |
| Inglés y oscuro | La hoja de la tarjeta en inglés y en oscuro, conducida a mano | Bien |
| Regresión corta | Panel, Registros, Presupuestos, Planificación, Ajustes, Grupos, importar, exportar y volver del fondo: por la suite unitaria completa. Ningún PR desde la build 5 toca esas pantallas fuera de lo de arriba | Sin interfaz propia: el tope de 30 min se gastó en lo nuevo |

### Los 23 rojos falsos de la suite completa

Todos son pruebas de cableado: leen el código fuente y comparan rutas. El árbol medido vivía en el scratchpad
(`/tmp/…`, enlace de `/private/tmp/…`). El binario guardó una forma de la ruta y el recorrido de ficheros devolvió la
otra, así que las rutas salían con un prefijo de más (`/medida/Yala/…`) o «no se encuentra». Las 30 suites se repitieron
desde un árbol en `~/Claude/worktrees/` con el mismo commit: 171 de 171 en verde. No hay nada que arreglar en la app.

## Hallazgos

| # | Qué | Gravedad | Frena | Desde | Estado |
|---|---|---|---|---|---|
| H1 | Conciliador en tarjeta: el cierre dice «Saldo en Yala: S/ -584.90.» con signo menos, cuando la pantalla anterior dice «Tu deuda terminaría en S/ 584.90» | baja | no | nuevo (#1572), nunca publicado | [YAL-617](https://linear.app/yala-pe/issue/YAL-617) |
| H2 | El campo de iCloud de las cuotas adelantadas no está desplegado | paso de subida | frena la subida hasta desplegarlo | nuevo (#1594) | Jürgen, consola de CloudKit |
| H3 | La web de staging no trae lo de paridad, IA ni conciliador (el bundle de staging no contiene esos textos) | de proceso | no | despliegues pendientes | La web se midió por sus pruebas, no en pantalla |
| H4 | Las pruebas de cableado dan rojos falsos si el repo vive bajo un enlace simbólico (`/tmp`) | de proceso | no | de siempre | Anotado aquí |

Lección fija de barridos: ningún hallazgo fue grave, así que no hizo falta medir contra 2.3.1 ni contra la build 5.
H1 nace en #1572, que entró después de la build 5.

## Tanda para Jürgen · 2.4 build 6

Lo que el simulador y las pruebas no cierran. Nada de esto frena la subida. Unos 15 minutos.

### 1 · Live Activity del correo del banco (TestFlight 2.4 (6), iPhone 14) — 8 min

Por qué se queda: aprobar desde el aviso crea un registro, así que un doble aprobado duplicaría datos. Además, un
correo real del banco y la pantalla bloqueada no se montan en el simulador. Card `YAL-561`.

1. Con el iPhone bloqueado, espera o provoca un gasto con tarjeta que llegue por el correo del banco.
2. En la pantalla bloqueada aparece la tarjeta de Yala con el comercio y el monto. El monto sale con los decimales de tu
   región.
3. A los 5 minutos llega el aviso. Mantenlo pulsado y elige aprobar. En la Bandeja ese gasto ya no está pendiente y en
   Registros está una sola vez.

### 2 · Apple Pay y lo de siempre

Siguen como en la build 5 (`docs/qa/barrido-2-4-build-5/tanda.md`, puntos 1 a 3): volver a iCloud con otro dispositivo,
el humo con un aviso real y vaciar entre dos teléfonos.

## Lo que pasó a done

| Card | Motivo | Evidencia |
|---|---|---|
| `YAL-599` Avisos que llegan de la nube | Un recordatorio que suena a la hora vieja no pierde ni duplica datos: no pasa el filtro doble | `AvisosDesdeNubeTests` (10), suite completa en verde |
| `YAL-364` El aviso abre la Bandeja | Ya hay prueba de interfaz del flujo completo; la parte de VoiceOver es accesibilidad | `InboxNotificationTapUITests`, 4 de 4 sobre el árbol medido |

## Lo que se queda

| Card o ticket | Qué lo retiene |
|---|---|
| `YAL-561` Live Activity del correo | Filtro doble: aprobar duplicaría datos, y un correo real y la pantalla bloqueada no se montan en el simulador (tanda, punto 1) |
| `YAL-408`, `YAL-421`, `YAL-420`, `YAL-406` Live Activity de Apple Pay | Un pago real de Apple Pay; sin cambios desde la build 2 |
| `YAL-56` Apple Pay en pausa | Un pago real de Apple Pay |
| `YAL-453` Mascota en presupuestos, estadísticas, hitos y Pro | Visto bueno visual de Jürgen, ya pedido en su artifact |
| `YAL-441` Mascota, tercera vuelta de maquetas | Decisión de diseño de Jürgen |
| `YAL-576` Web: cuentas y categorías directo | Espera a que Dan encienda la escritura web; no es del iPhone ni de la build 6 |
| `YAL-43` Primeros pasos guardado en la cuenta | Decisión de Jürgen |
| `YAL-37` Yala web: entrar en producción | Cuentas de Jürgen en producción; no es prueba de la app |
| `2026-12-10-cuotas-2-4-device-qa`, `2026-12-09-ventas-en-cuotas-2-4`, `groups-settlement-reminder-stale-clock` | Como en la build 5: cuotas en el iPhone y la venta entre dos teléfonos siguen en su guion; el reloj del recordatorio no cambió |
| `2026-11-22-cuenta-limite-tarjeta-campo-sincronizado` | Su campo `CD_creditLimit` ya está en Production (medido hoy con `cktool`); la prueba en el iPhone sigue pendiente y no cambió desde la build 5 |
| `2026-11-21-ia-ampliada-produccion-navegadores-publicada`, `2026-12-02-fluidez-panel-y-scroll`, `2026-12-03-legal-y-privacidad-2-3-1`, `2026-12-03-solo-gastos-lote-d-fuera-de-pantalla`, `2026-12-04-tirones-registros-y-panel-2-3-1`, `cloud-activation-time-is-unmeasured-between-the-claim-and-the-cutover`, `insights-small-recurring-spending-card`, `new-record-suggests-previous-descriptions`, `onboarding-sigue-los-estilos-del-resto-de-la-app`, `own-telemetry-panel-by-sections`, `scheduled-payments-show-subscription-logos`, `siri-free-users-on-device-model-awaits-decision` | Tickets de 2.3 o 2.3.1: no son de 2.4, fuera del alcance como en las builds 3 y 5. Ninguno cambió desde la build 5 |

## iPhone 14 y datos de prueba

- **iPhone 14:** no se usó. Era de noche y no había nada nuevo que exigiera el aparato fuera de la tanda.
- **Datos `PRUEBA-…` en cuentas reales: ninguno creado, ninguno borrado.** Todo corrió en el simulador con semillas
  `-uitest-*`, que se borran al reinstalar.

## Tiempo

- Compilar: 17 min (todo) + 17 min (solo unitarias, desde la ruta real). Unitarias: 12 min. Interfaz: 25 min + 3 min de
  capturas (`test_capturas` del conciliador en claro y oscuro).
- Web: 5 s de pruebas tras `npm ci`.

## Saltado o asumido sin preguntar

- **Se midió la integración de 2.4 con los seis PR abiertos, no `origin/2.4` a secas.** Eran la mitad de lo que el encargo
  pedía barrer (cuotas, metas, Bandeja, conciliador), tenían el auto-merge puesto y se mergean sin conflicto. Medir
  `origin/2.4` habría dejado fuera lo principal. No se subió nada.
- **La suite de interfaz completa no se corrió.** Son más de 400 clases y el tope es de 30 min. Se corrieron las 11 de lo
  nuevo; el resto lo cubren el CI de cada PR y la nocturna.
- **Ni pt-BR ni XXL en el simulador para lo nuevo:** se agotó el tope de interfaz. El XXL de lo nuevo lo fijan
  `PulidoChico24UITests` y las capturas AX de #1572 y #1574. El portugués se vio en el correo de invitación.
- **La web no se vio en pantalla:** staging no trae lo nuevo y desplegar está fuera del encargo.
- **La tanda va dentro de esta nota**, no en `docs/qa/`: el `toca:` del encargo solo permite este fichero.
- **El simulador iPhone 17 Pro se borró de contenido y no se eliminó:** es el único de la Mini y lo usan las demás
  sesiones por su nombre.

## Decidido sin consultar

- H1 va a Backlog como card y no se arregla aquí: pide una clave nueva en 16 idiomas, que no es un arreglo trivial.
- El despliegue de CloudKit no lo hizo esta sesión: el encargo prohíbe tocar Production. Tampoco se importó el campo a
  Development, porque eso cambia un sistema compartido y la subida lo verá igual.

## Lección

- Las pruebas de cableado comparan rutas como texto: un árbol de medida bajo `/tmp` da decenas de rojos falsos. El árbol
  de medida va en `~/Claude/worktrees/`, no en el scratchpad.
