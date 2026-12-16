# Yala 2.4 (build 4) — inventario del paso 0

Medido el 16-dic-2026 a las 13:35 (Lima) sobre `origin/2.4` = `bfecb942b` (merge del PR #1515).

## Resultado: no se sube

El rediseño de la Bandeja (#1501) **no está** dentro de `origin/2.4`. El encargo pide no subir en ese caso:
no hay rama de versión, ni archivo, ni build 4 en App Store Connect. Tampoco se midieron iCloud, Supabase ni el
Worker: sin base de build no hay nada que comparar.

### Por qué no entró

- #1501 está abierto, sin conflicto y en cola de auto-merge, pero su check requerido `tests` salió rojo
  (corrida 49854678725): falla `webapp` y `Unit tests (tanda 1)`.
- El fallo de `webapp` **no es del PR**: la rama 2.4 está roja en el mismo test desde sus dos últimos merges
  (`94cac7945` y `bfecb942b`). `test/lote5.test.ts › los rótulos del lote 5 son los de la app › es-AR` espera
  «Debés» y recibe «Debes» (voseo de es-AR).
- Mientras ese test siga rojo en 2.4, ningún PR de la mascota entra por auto-merge: todos heredan el rojo.

## PR de la mascota y de la Bandeja

«Sí» = su commit de merge está en la base (`git merge-base --is-ancestor`).

| PR | Qué es | Estado | En la base |
|---|---|---|---|
| #1501 | Bandeja con encabezado compacto y Yala IA en el (i) del título | abierto, auto-merge, `tests` rojo | **no** |
| #1492 | Yala IA en el chat: avatar, píldoras bajo el saludo, oreja al dictar | abierto, auto-merge, `tests` en curso | no |
| #1493 | Yala IA en vacíos, carga lenta, errores y Ajustes › Yala IA | abierto, auto-merge, `tests` en curso | no |
| #1494 | Yala IA en presupuestos, estadísticas, hitos y Yala Pro | abierto, auto-merge, `tests` en curso | no |
| #1496 | Yala IA en el (i) de Ajustes, Grupos y el resto | abierto, auto-merge, `tests` en curso | no |
| #1497 | La Gota en los íconos de ayuda de Panel, Planificación, Reportes y formularios | mergeado | **sí** |
| #1498 | El aviso abre la Bandeja con la fila resaltada; comercio sin prefijo de pasarela | abierto, auto-merge, `tests` en curso | no |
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

## Para retomar

1. 2.4 en verde en `webapp` (rótulo es-AR «Debés»).
2. #1501 dentro de 2.4 (y, si se puede, #1492, #1493, #1494, #1496 y #1498).
3. Relanzar este encargo: su paso 0 vuelve a medir y, con #1501 dentro, sube.
