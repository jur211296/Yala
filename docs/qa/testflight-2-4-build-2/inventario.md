# TestFlight 2.4 build 2 · inventario

Medido el 13-dic-2026 entre las 20:20 y las 22:45 (Lima), en la Max. Archivado sobre `origin/2.4` en `903d6892e`
(merge de #1457) más el commit de versión de esta rama. Todo en solo lectura: esta sesión no desplegó nada.

## Veredicto

**Se subió Yala 2.4 (2).**

- **Primer intento (20:20), frenado.** La tarjeta índigo (#1466), los textos de la isla (#1465) y las cuotas con
  intereses (#1457) seguían fuera de 2.4. Los frenaba el job `gateway` en rojo, que el ruleset exige. No se subió
  código viejo: checkpoint y card «Espera decisión».
- **Causa del rojo:** la prueba «ni el importe ni el comercio llegan a los logs» de
  `gateway/test/applepay-pendiente.test.ts` dependía del día del reloj. Hacía el POST con `paid_at = Date.now()` y el
  mismo id que el pago fechado el 12-dic; al chocar, se quedaba la hora real, y desde el 13-dic el correo del banco ya
  no casaba. No tenía relación con #1463 ni con #1464. El código del servidor está bien.
- **Arreglo (decisión de Jürgen en el chat):** #1470 da otro id al POST. La suite del gateway pasa entera (1160 pruebas,
  94 omitidas) y el typecheck también. Mergeado. Después se actualizaron las ramas de #1457, #1465, #1466 y #1467 (un
  rerun no recoge el arreglo de la base), y entraron las cuatro por su auto-merge.
- **Archivado y verificación previa:** `asc xcode archive` (Release, firma automática con `-allowProvisioningUpdates`)
  y `scripts/asc-preflight.sh` → OK: sin claves en el binario y sin campos de iCloud pendientes. La app y las cuatro
  extensiones dicen 2.4 (2) en `plutil`; `YalaNotificacionSinDuplicar.appex` está en `PlugIns/` y firmada
  (`codesign --verify --deep --strict`).
- **Sentry:** el paso automático del scheme subió los 5 dSYM y asoció los commits a `com.jurgenschmidt.yala@2.4+2`. La
  pasada a mano confirmó «all files are on the server».
- **App Store Connect:** `asc xcode export --wait`; la build quedó procesada `VALID`, con cifrado exento. Está en el
  grupo «Test interno» (recibe todas las builds; 2 testers con TestFlight instalado, los mismos de la build 1). «Qué
  probar» cargado en es-MX desde `notas-que-probar.txt` (2858 caracteres).
- **Aviso del exportado, no frena:** el mismo de la build 1. Xcode no sube a Apple los símbolos de `Sentry.framework`,
  porque el paquete no trae su dSYM.
- **Número:** `asc builds next-build-number` → 2. `CURRENT_PROJECT_VERSION` 2 y `MARKETING_VERSION` 2.4 en los 28
  bloques.

## Barrido

`docs/qa/barrido-2-4-build-2/informe.md` (#1467): «La subida puede seguir: sí», con la condición de que entraran #1465
y #1466. Ya entraron. Las cuotas con intereses (#1457) **no se barrieron**: entraron después. Llevan sus pruebas
(86 unitarias y 13 casos de interfaz en su PR) y van en «Qué probar primero».

## PR con base 2.4 desde la build 1

| PR | Qué | ¿En la build 2? |
|---|---|---|
| #1441 | Editar cuotas ya no multiplica el precio o la TEA por 100 | sí |
| #1442 | Los pagos ya registrados no vuelven a la Bandeja | sí |
| #1443, #1445, #1450, #1458 | Maquetas (docs) | sí (sin efecto en la app) |
| #1444, #1471 | Informe del tablero y destrabe diario (docs) | sí (sin efecto en la app) |
| #1446 | Fila «Cuotas» en el detalle y primera cuota con su corte | sí |
| #1447 | El corte de la tarjeta cuadra con el banco | sí |
| #1448 | Préstamo: una sola fila en Planificados | sí |
| #1449 | Chip de cuotas junto a «Yo» | sí |
| #1451 | Préstamo: el asistente y el formulario cambian | sí |
| #1452 | Préstamo: logo del banco | sí |
| #1453 | Préstamo: pantalla propia y «Terminar el préstamo» | sí |
| #1454 | Pasar a cuotas una compra que ya iba en cuotas | sí |
| #1455 | La tarjeta en tres partes | sí |
| #1456 | Pasar a cuotas parte del saldo inicial | sí |
| #1457 | Cuotas con intereses: el interés se apunta solo en cada corte | sí |
| #1459 | Tarjeta de Apple Pay con cuenta y categoría, y que se vaya | sí |
| #1460 | El servidor no avisa dos veces el mismo gasto (app + servidor) | sí (la parte de la app) |
| #1461 | La tarjeta pasa a «El banco lo confirmó» por push (app + servidor) | sí (la parte de la app) |
| #1462 | Editar conserva la primera cuota | sí |
| #1463 | Marcas ≈ | sí |
| #1464 | Fondo de los campos | sí |
| #1465 | «Aprobar en Yala», «Falta la cuenta» y monto corto en la isla | sí |
| #1466 | Las cuatro tarjetas índigo con logo | sí |
| #1467 | Barrido de la build 2 (informe y una prueba de interfaz) | sí (sin efecto en la app) |
| #1469 | Marketing de la semana 9 | sí (sin efecto en la app) |
| #1470 | Arreglo de la prueba del gateway | sí (sin efecto en la app) |

No queda ningún PR abierto contra 2.4 aparte de este.

**Cards:** YAL-420 y YAL-421 (identidad de la Live Activity) y YAL-400 (cuotas con intereses) entran en la build. YAL-406
y YAL-408 llevan la parte de la app, y el servidor espera a Dan.

## Despliegues, medidos en solo lectura

| Pieza | Cómo | Resultado |
|---|---|---|
| iCloud | Clases `@Model` cambiadas entre `8c607ca325` y `903d6892e`; y la verificación previa | Ninguna. Sin campos pendientes de desplegar. El esquema de Producción de la build 1 vale |
| Supabase | `git diff 8c607ca325 origin/2.4 -- '*.sql' qa/cloud gateway/migrations supabase` | Sin migraciones de Supabase. Solo `gateway/migrations/0009_applepay_pendiente.sql` (D1 del Worker, Dan) |
| Worker del gateway | `GET /config` de producción y staging | `manifestVersion 18`, `groupsManifestVersion 5`, igual que `capability_manifest.json` y `group_capability_manifest.json` |
| Servidor de Apple Pay | `POST /mail/applepay-pendiente` | 404 en los dos, igual que una ruta inexistente: **espera despliegue de Dan** (migración 0009, ruta, cron y bandera `LIVEACTIVITY_PUSH`). No frena la app: sin él, la tarjeta se termina como hoy |
| Job `gateway` del CI | Checks de 2.4 | Verde desde #1470. Ya no frena el despliegue de Dan |

## Pase de estrés

No se corrió en esta sesión: esta sesión no cambió nada de la interfaz. Lo nuevo de la interfaz pasó por el barrido
(iPhone 17 Pro y 16e, claro y oscuro, cuatro idiomas). Las cuotas con intereses no se miraron con datos de peor caso.
