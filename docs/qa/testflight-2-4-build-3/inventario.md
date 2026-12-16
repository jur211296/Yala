# TestFlight 2.4 build 3 · inventario

Medido el 15-dic-2026 desde las 19:25 (Lima), en la Max. Archivado sobre `8c9336bed` (rama del barrido, #1500) más el
commit de versión de esta rama. Todo en solo lectura: esta sesión no desplegó nada.

## Veredicto

**Se subió Yala 2.4 (3).**

- **Archivado y verificación previa:** `asc xcode archive` (Release, firma automática con `-allowProvisioningUpdates`) y
  `bash scripts/asc-preflight.sh` → OK. La app y las cuatro extensiones dicen 2.4 (3) en `plutil`, van en `PlugIns/` y
  firmadas (`codesign --verify --deep --strict`).
- **Sentry:** el paso automático subió los 5 dSYM y asoció los commits a `com.jurgenschmidt.yala@2.4+3`. La pasada a mano
  confirmó «all files are on the server».
- **App Store Connect:** `asc xcode export --wait`; procesada `VALID`, sin cifrado que declarar, en prueba interna
  (`IN_BETA_TESTING`) en el grupo «Test interno» (2 testers). «Qué probar» cargado en es-MX desde
  `notas-que-probar.txt` (2883 caracteres).
- **Aviso del exportado, no frena:** el mismo de las builds 1 y 2, los símbolos de `Sentry.framework`. Ninguno nuevo.
- **Número:** `asc builds next-build-number` → 3. `CURRENT_PROJECT_VERSION` 3 y `MARKETING_VERSION` 2.4 en los 28 bloques.

## Base

- El barrido midió `21d270b28` (merge de #1495) y añadió tres arreglos en su PR. La base es la punta de esa rama.
- `origin/2.4` seguía en `21d270b28` al empezar, así que **nada entró sin barrer**.
- `docs/qa/barrido-2-4-build-3/informe.md`: «La subida puede seguir: sí». Suite unitaria entera en verde (19.327 casos) y
  51 casos de interfaz.

## PR con base 2.4 desde la build 2

«Sí» = su commit está en la base (`git merge-base --is-ancestor`).

| PR | Estado | Qué | ¿En la build 3? |
|---|---|---|---|
| #1468 | mergeado | Versión, inventario y notas de la build 2 | sí |
| #1469, #1470, #1471 | mergeados | Marketing, prueba del servidor y destrabe diario | sí (ya estaban en la build 2) |
| #1472 | mergeado | Importar y exportar: nombres que casan, vista previa, PDF sin divisa, Excel con números | sí |
| #1473 | mergeado | Grupos: invitaciones que no se pierden ni caducan sin aviso | sí |
| #1474 | mergeado | Maquetas del chip «Avisos» (docs) | sí (sin efecto en la app) |
| #1475 | mergeado | Los avisos de grupo que piden algo llegan con su tipo | sí |
| #1476 | mergeado | Bandeja: chip «Avisos» y franja «Por vencer» | sí |
| #1477 | mergeado | Textos del chip «Avisos» en los 16 idiomas | sí |
| #1478, #1479, #1484 | mergeados | Maquetas de la mascota (docs) | sí (sin efecto en la app) |
| #1480 | mergeado | Volver a iCloud sin restos | sí |
| #1481 | mergeado | El mismo gasto de grupo ya no sale dos veces en Pendientes | sí |
| #1482 | mergeado | «Te pagó» con su tipo, chip a la vista en el SE y Apple Pay en pausa sin aviso | sí |
| #1483 | mergeado | Vaciar datos sin restos | sí |
| #1485 | mergeado | Una lectura fallida ya no dice «sin datos»; avisos de presupuesto con tu regla | sí |
| #1487 | mergeado | Mascota: el componente y el (i) de ayuda | sí |
| #1488 | mergeado | Cinco pruebas viejas vuelven a verde | sí (sin efecto en la app) |
| #1489 | mergeado | Mascota en Grupos | sí |
| #1490 | mergeado | Mascota en el permiso de avisos y los tutoriales | sí |
| #1491 | mergeado | Mascota en la bienvenida, Primeros pasos y el primer registro | sí |
| #1495 | mergeado | Mascota junto al logo en las tarjetas en vivo | sí |
| #1500 | abierto, en auto-merge | Barrido: tres arreglos menores y la prueba del servidor | **sí** (la base es su rama) |
| #1486 | abierto | Bandeja: guardar un movimiento como transferencia | no: para la build 4 |
| #1492 | abierto | Mascota en el chat | no: para la build 4 |
| #1493 | abierto | Mascota en vacíos, carga, errores y su interruptor en Ajustes | no: para la build 4 |
| #1494 | abierto | Mascota en presupuestos, estadísticas, hitos y Yala Pro | no: para la build 4 |
| #1496, #1497 | abiertos | Mascota en el resto de los (i) | no: para la build 4 |
| #1498 | abierto | El aviso abre la Bandeja en su fila y el comercio sale sin prefijo | no: para la build 4 |
| #1499 | abierto | La vista grande del aviso de pago automático | no: para la build 4 |

## Cards hechas desde la build 2

**Entran en la build 3:**

- Importar y exportar (#1472): YAL-85, YAL-87, YAL-88, YAL-89, YAL-109.
- Invitaciones de grupos (#1473): YAL-65, YAL-72, YAL-73, YAL-74, YAL-81, YAL-107.
- Bandeja (#1475, #1476, #1477, #1481, #1482): YAL-431, YAL-432, YAL-433, YAL-434, YAL-442.
- Volver a iCloud (#1480): YAL-8, YAL-16, YAL-17, YAL-18.
- Vaciar datos (#1483): YAL-2, YAL-3, YAL-5, YAL-6.
- Pantallas honestas y presupuestos (#1485): YAL-61, YAL-62, YAL-130, YAL-440, YAL-444.
- Mascota (#1487, #1489, #1490, #1491, #1495): YAL-447, YAL-449, YAL-450, YAL-451, YAL-454.
- Barrido (#1500): YAL-467.
- Sin efecto en la app: YAL-430, YAL-438, YAL-443 (maquetas); YAL-52, YAL-383, YAL-413, YAL-414, YAL-416, YAL-418,
  YAL-419, YAL-425 (pruebas, #1488); YAL-423 (subida de la build 2).

**Hechas, pero no entran en la build 3** (su PR sigue abierto): YAL-362 (#1486), YAL-448 (#1492), YAL-452 (#1493),
YAL-456 (#1496), YAL-455 (#1497), YAL-363 (#1498), YAL-465 (#1499).

**Abiertas en el tablero con su código ya dentro** (#1482): YAL-56, YAL-105, YAL-436 y YAL-437 siguen en Backlog.

## Despliegues, medidos en solo lectura

| Pieza | Cómo | Resultado |
|---|---|---|
| iCloud, Producción | `xcrun cktool export-schema --environment production`, contenedores `yala` y `yala.dev` | Idénticos a `Cloudkit Schemas/yala-production.ckdb` y `yala_dev-production.ckdb`. `pendingProductionDeploy` vacío |
| `@Model` cambiados | `git diff 903d6892e 8c9336bed` | Uno: `SyncCursor.reverseExitWindowOpen`. Vive en un almacén local que no va a iCloud: no necesita despliegue |
| Pruebas de esquema | `PersonalCloudKitSchemaParityTests` y `CloudSyncSchemaParityTests` | En verde (con `ImportUndoTrasVaciarTests`: 48 pruebas en 3 suites) |
| Supabase | `git diff 903d6892e 8c9336bed -- '*.sql' qa/cloud gateway supabase` | Sin migraciones. Lo único que cambia en el servidor es una prueba |
| Worker del gateway | `GET /config` de producción y staging | `manifestVersion` 18 y `groupsManifestVersion` 5, igual que los dos manifiestos |
| Servidor de Apple Pay | `POST /mail/applepay-pendiente` | 404 en los dos: **sigue esperando el despliegue de Dan**, como en la build 2. No frena la app |

## Pase de estrés

No se corrió aquí: esta sesión no toca la interfaz. Lo nuevo pasó por el barrido en iPhone SE y 17 Pro, claro y oscuro,
cinco idiomas y letra XXL.
