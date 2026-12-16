# TestFlight 2.4 build 4 · inventario

Medido el 16-dic-2026 en la Mini. Archivado sobre `f8dc22dfd` (merge del PR #1501, la Bandeja) más el commit de versión
de esta rama. Todo en solo lectura: esta sesión no desplegó nada.

## Veredicto

**Se subió Yala 2.4 (4)**, con el rediseño de la Bandeja dentro.

- **Primer intento (13:35), no se subió:** la Bandeja no había entrado. La rama 2.4 estaba roja en una prueba de la web
  (rótulo «Debés» en español de Argentina) y ese rojo frenaba el auto-merge de todos los PR de la mascota. Jürgen eligió
  arreglarlo y subir: PR #1517 (entró a las 13:59), los PR de la mascota actualizados con 2.4 y la cola del CI
  reordenada para que la Bandeja corriera primero. La Bandeja entró a las 16:46.
- **Archivado y verificación previa:** `asc xcode archive` (Release, firma automática con `-allowProvisioningUpdates`) y
  `bash scripts/asc-preflight.sh` → OK. La app y las cuatro extensiones dicen 2.4 (4) en `plutil`, van en `PlugIns/` y
  firmadas (`codesign --verify --deep --strict`).
- **Sentry:** el post-action subió los 5 dSYM y asoció los commits a `com.jurgenschmidt.yala@2.4+4`.
- **App Store Connect:** `asc xcode export --wait`; procesada `VALID`, sin cifrado que declarar, en prueba interna
  (`IN_BETA_TESTING`). El grupo «Test interno» recibe todas las builds solo (asignarlo a mano lo rechaza Apple).
  «Qué probar» cargado en es-MX desde `notas-que-probar.txt` (2836 caracteres).
- **Aviso del exportado, no frena:** el de siempre, los símbolos de `Sentry.framework`. Ninguno nuevo.
- **Número:** `asc builds next-build-number` → 4. `CURRENT_PROJECT_VERSION` 4 y `MARKETING_VERSION` 2.4 en los 28 bloques.

## Base

- `origin/2.4` = `f8dc22dfd` a las 16:46, justo tras entrar la Bandeja. Lo que entre después va a la build 5.
- Lo nuevo frente a la build 3 (`git log --first-parent 9d0716694..f8dc22dfd`): #1501, #1517, #1515, #1509, #1512,
  #1505, #1497, #1508, #1507, #1499, #1506, #1504, #1503.

## Despliegues, medidos en solo lectura

| Pieza | Cómo | Resultado |
|---|---|---|
| iCloud, Producción | `xcrun cktool export-schema --environment production`, contenedores `yala` y `yala.dev` | Idénticos a `Cloudkit Schemas/yala-production.ckdb` y `yala_dev-production.ckdb` |
| `@Model` cambiados | `git diff 8c9336bed origin/2.4` | Ninguno: los dos ficheros que nombran `@Model` solo cambian comentarios |
| Supabase | `git diff 8c9336bed origin/2.4 -- '*.sql' qa/cloud gateway supabase` | Sin migraciones. En el gateway solo cambian un comentario y una prueba |
| Worker del gateway | `GET /config` de producción y staging | `manifestVersion` 18 y `groupsManifestVersion` 5, igual que los dos manifiestos |

## Pruebas de lo nuevo

- La Bandeja pasó en CI sus pruebas unitarias (tres tandas), web, gateway y panel antes de entrar.
- Sus dos pruebas de interfaz nuevas (`MascotaBandejaUITests`, `BandejaIAAvisoUITests`), que el CI no corre, en el
  simulador (iPhone 17 Pro, Yala Dev): **6 de 6 en verde**. Encabezado compacto, «Seleccionar» con texto, «Guardar los
  2 listos» abajo, Yala IA al día y en el (i) del título, y el aviso de Yala IA en la Bandeja.
- Pase de estrés: no aplica. Esta sesión no cambia la interfaz; la Bandeja la probó su propio PR.

## PR de la mascota y de la Bandeja

«Sí» = su commit de merge está en la base (`git merge-base --is-ancestor`).

| PR | Qué es | Estado | En la base |
|---|---|---|---|
| #1501 | Bandeja con encabezado compacto y Yala IA en el (i) del título | mergeado 16:46 | **sí** |
| #1492 | Yala IA en el chat: avatar, píldoras bajo el saludo, oreja al dictar | abierto, auto-merge, pruebas en cola | no |
| #1493 | Yala IA en vacíos, carga lenta, errores y Ajustes › Yala IA | abierto, auto-merge, pruebas en cola | no |
| #1494 | Yala IA en presupuestos, estadísticas, hitos y Yala Pro | abierto, auto-merge, pruebas en cola | no |
| #1496 | Yala IA en el (i) de Ajustes, Grupos y el resto | abierto, auto-merge, pruebas en cola | no |
| #1497 | La Gota en los íconos de ayuda de Panel, Planificación, Reportes y formularios | mergeado | **sí** |
| #1498 | El aviso abre la Bandeja con la fila resaltada; comercio sin prefijo de pasarela | abierto, auto-merge, pruebas en cola | no |
| #1499 | Aviso del pago automático: la vista grande enseña el pago | mergeado | **sí** |
| #1486 | Guardar un movimiento detectado como transferencia entre cuentas | abierto, auto-merge, **en conflicto** | no |

## Resto de PR con base 2.4 desde el #1486

| PR | Qué es | Estado | En la base |
|---|---|---|---|
| #1487 | Mascota: la Gota como componente y el (i) de ayuda | mergeado | sí |
| #1488 | Cinco pruebas viejas en rojo vuelven a verde | mergeado | sí |
| #1489 | Mascota en Grupos | mergeado | sí |
| #1490 | Mascota en avisos y tutoriales | mergeado | sí |
| #1491 | Mascota en bienvenida, Primeros pasos y primer registro | mergeado | sí |
| #1495 | Yala IA junto al logo en las Live Activities | mergeado | sí |
| #1500 | Barrido antes de la build 3 | mergeado | sí |
| #1502 | Yala 2.4 (3) en TestFlight | mergeado | sí |
| #1503 | Lote L27 · iPad | mergeado | sí |
| #1504 | Texto grande y VoiceOver | mergeado | sí |
| #1505 | Pruebas de interfaz estables en iPhone y iPad | mergeado | sí |
| #1506 | Destrabe diario del 15-dic | mergeado | sí |
| #1507 | Lote L29: miles, voseo es-AR, «Crear mi plan» | mergeado | sí |
| #1508 | Pruebas unitarias lentas | mergeado | sí |
| #1509 | Lote L30 · miles de registros sin congelar | mergeado | sí |
| #1510 | «Volver a Pro» y comparación de ofertas | abierto | no |
| #1511 | Buscar gastos en un grupo · invitar por correo | abierto | no |
| #1512 | Panel de telemetría | mergeado | sí |
| #1513 | Vuelta a iCloud de una cuenta migrada | abierto | no |
| #1514 | CI: compilar pruebas sin repetir trabajo | abierto | no |
| #1515 | Set de prueba de /eval-builder | mergeado | sí |

## Para la build 5

- #1492 (chat), #1493 (vacíos, errores y el interruptor de Yala IA), #1494 (presupuestos, estadísticas, hitos, Pro),
  #1496 (el (i) de Ajustes y Grupos), #1498 (el aviso abre la Bandeja): en cola de auto-merge, con 2.4 al día.
- #1486 (transferencia entre cuentas): en conflicto.
- #1510, #1511, #1513, #1514: abiertos.
