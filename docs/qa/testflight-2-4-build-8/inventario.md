# TestFlight 2.4 build 8 · inventario

Medido entre el 23-dic-2026 a las 23:20 y el 24-dic a las 06:35 (Lima), en la Max. Base archivada: el árbol `3e48a985`, idéntico al
de `origin/2.4` en `be096d477` (merge de #1697). Esta sesión no desplegó nada: iCloud, Cloudflare y Supabase, solo lectura.

## Veredicto

**Subida.** Yala 2.4 (8) está en TestFlight para «Test interno», procesada (**VALID**), con Sentry activo, el preflight en OK, la app
y las cuatro extensiones firmadas en 2.4 (8) y las notas de «Qué probar» en es-MX. No se envió a la tienda ni a grupos externos.

**No falta ninguna pieza de la app.** Queda abierto un solo PR contra `2.4`, #1695: borrador con material de la tienda de OpenAI.

## Cómo entraron los PR abiertos

- El barrido (`tickets/done/barrido-final-2-4.md`) dice que la subida puede seguir.
- **Había 15 PR abiertos con la app terminada**, sin rojos de prueba, esperando máquina macOS. Entraron juntos por **#1697**, con sus
  commits sin reescribir. Cinco (#1678, #1679, #1680, #1682 y #1691) entraron antes por su cuenta; los otros diez, con él.
- **#1685 con #1693** dejaban tres pruebas en rojo. El arreglo del barrido va en #1697.
- **CI de #1697:** `tests`, `coverage-index` y `gateway` en verde. Una tanda cayó dos veces porque GitHub no dio máquina y pasó al
  tercer intento. Entró a las 06:28.

## Subida

- **Número:** `asc builds next-build-number` → 8. `CURRENT_PROJECT_VERSION` 8 y `MARKETING_VERSION` 2.4 en los 28 bloques.
- **Pruebas sobre el árbol archivado:** `Yala` y `Yala Dev` compilan. Unitaria entera: 20.454 pruebas, con una suite en rojo, «Volver a
  Pro · sandbox de StoreKit», conocida por fallar a ratos en la corrida completa y verde al repetirla aparte. Interfaz: 3 de 3 en lo que
  toca el arreglo; el barrido corrió 66 de 66 sobre la misma suma.
- **Archivado:** `asc xcode archive` (Release, `generic/platform=iOS`, `-allowProvisioningUpdates`, DerivedData nuevo), Xcode 27.3.
  **ARCHIVE SUCCEEDED**. Se hizo a las 00:01, con #1697 en la cola del CI, desde su punta `f8c63fdb6`. Se subió solo después de que
  entrara y de comprobar que el árbol de `2.4` es el mismo.
- **Versiones y firma** (`plutil`, `codesign --verify --strict`; la app, también con `--deep`): `Yala.app` y, dentro de `PlugIns/`,
  `YalaNotificacionAprobar`, `YalaNotificacionSinDuplicar`, `YalaShare` y `YalaWidgetsExtension`. Las cinco en 2.4 (8) y firmadas.
- **Preflight** (`bash scripts/asc-preflight.sh` sobre el `.xcarchive`), salida literal:

```
✅ OPENAI_API_KEY ausente del binario.
✅ EXCHANGE_RATE_API_KEY ausente del binario.
✅ SENTRY_DSN presente en el binario.
✅ Sin campos de iCloud pendientes de desplegar.

✅ Pre-flight OK — el build es seguro para subir.
```

- **Sentry:** 5 dSYM subidos y commits asociados a `com.jurgenschmidt.yala@2.4+8`.
- **App Store Connect:** `asc xcode export --wait` → **EXPORT SUCCEEDED**. Único aviso, el de siempre: los símbolos de
  `Sentry.framework`. Ninguno nuevo.
- **TestFlight:** build `de211cd3`, subida `COMPLETE` y **VALID** a las 06:34; sin cifrado que declarar, `IN_BETA_TESTING`. «Test
  interno» tiene acceso a todas las builds: no admite asignación a mano. «Qué probar» comprobado igual a `notas-que-probar.txt`.

## Despliegues, medidos en solo lectura

| Pieza | Cómo | Resultado |
|---|---|---|
| iCloud, Production y Development | `xcrun cktool export-schema`, contenedores `yala` y `yala.dev` | Los cuatro iguales a los `.ckdb` del repo, y Production igual a Development. **Nada que desplegar** |
| `@Model` cambiados | `git diff 98205d314 -- Yala/Models` | Ningún campo nuevo. `pendingProductionDeploy` vacío; la paridad de esquema, en verde |
| Worker del gateway | `GET /config` y `wrangler deployments list` | Manifiesto 19 en producción y staging, igual que el repo. Producción, del 23-dic 12:15 UTC; staging, del 21-dic. **Faltan #1680 y #1682** en los dos: `statement.match` y la tabla de cuotas de `statement.read` |
| D1 del gateway | `wrangler d1 migrations list --remote` | Nada pendiente en los dos entornos |
| Supabase | `git diff 98205d314 -- '*.sql'` | Ningún SQL nuevo desde la build 7. No se consultó la base: esta máquina no tiene sesión. Inferido: `web8_02`, que faltaba en la build 7, está, porque el Worker ya anuncia el manifiesto 19 |
| Yala web | `wrangler deployments list` | Producción, del 22-dic 12:27 UTC. **Faltan #1684 y #1693** |
| Sitio, `yala-app.pe/pro` | `GET` | 200. En la build 7 daba 404 |

**Para Dan, no frena la app:**

1. `gateway/` a staging y producción, desde `2.4`. Hasta entonces, al conciliar solo preguntan las reglas del teléfono y las compras en
   cuotas de la tabla del banco no se leen.
2. Yala web a producción. Hasta entonces, editar ahí una devolución la guarda como gasto, y el corte de una tarjeta creada a mitad de
   ciclo no coincide con la app.

## Conocido, no frena

- Conciliar: «1 coinciden», «Registrar 1» sin nada marcado y el título del ciclo cortado en un iPhone SE:
  [YAL-747](https://linear.app/yala-pe/issue/YAL-747).
- Un pago de grupo atrasado que ya se unió a un cargo del banco: si lo descartas, Yala se salta el mes siguiente. Con otros tres casos
  menores, en [YAL-748](https://linear.app/yala-pe/issue/YAL-748). Leído en el código, sin reproducir.

## PR con base 2.4 desde la build 7

Desde #1641, el de la build 7. «En la base» = su commit es ancestro de `be096d477`. #1643 y #1687 fueron contra `1.0`.

| PR | Qué es | Estado | Commit de merge | En la base |
|---|---|---|---|---|
| [#1641](https://github.com/jur211296/Yala/pull/1641) | Yala 2.4 build 7 en TestFlight: versión, notas e inventario | mergeado | `553a1b350` | sí |
| [#1642](https://github.com/jur211296/Yala/pull/1642) | docs(auditoria): instrucciones de Yala para el modelo nuevo, propuesta en tres lotes | mergeado | `4cbbda1f4` | sí |
| [#1644](https://github.com/jur211296/Yala/pull/1644) | Limpieza de las instrucciones de Yala para el modelo nuevo | mergeado | `d3f9dc6e7` | sí |
| [#1645](https://github.com/jur211296/Yala/pull/1645) | Web: Cuentas, el detalle del registro y el conciliador cuentan las cuotas adelantadas | mergeado | `f84bb7944` | sí |
| [#1646](https://github.com/jur211296/Yala/pull/1646) | fix(gateway): el aviso único respeta el silencio, y la tarjeta trae cuenta regresiva y marca de unida | mergeado | `b052fa23c` | sí |
| [#1647](https://github.com/jur211296/Yala/pull/1647) | fix(webapp): un corte de lectura no hace olvidar las cuotas adelantadas | mergeado | `b8b170a27` | sí |
| [#1648](https://github.com/jur211296/Yala/pull/1648) | Flujo de caja: cada préstamo con su fila y sin contarlo dos veces; dos pruebas del CI estables | mergeado | `ab30a2bc8` | sí |
| [#1649](https://github.com/jur211296/Yala/pull/1649) | Bandeja: lo apuntado en Yala web sale con su etiqueta «Yala web» | mergeado | `d41d325c8` | sí |
| [#1650](https://github.com/jur211296/Yala/pull/1650) | Boleta al céntimo, tarjeta con tu deuda en positivo y aviso propio para los préstamos | mergeado | `0a2c7eaec` | sí |
| [#1651](https://github.com/jur211296/Yala/pull/1651) | Estadísticas traba menos al abrir, y un gasto de grupo repetido ya no cuenta doble | mergeado | `416a700c8` | sí |
| [#1652](https://github.com/jur211296/Yala/pull/1652) | Pruebas: «Volver a Pro», la tarjeta de un pago y «Cómo usas Yala» dejan de fallar a ratos | mergeado | `25d12babe` | sí |
| [#1653](https://github.com/jur211296/Yala/pull/1653) | Build 7: ayuda de widgets sin desborde, × en «Presupuestos para ti» y logos reales de los asistentes | mergeado | `5713e595f` | sí |
| [#1654](https://github.com/jur211296/Yala/pull/1654) | feat(mascota): la mascota flota separada del «+» y lo de Yala IA queda en orden | mergeado | `e46589a2f` | sí |
| [#1655](https://github.com/jur211296/Yala/pull/1655) | La mascota en Salud financiera, dentro de Grupos y en el resumen con IA de Estadísticas | mergeado | `9518d1d4d` | sí |
| [#1656](https://github.com/jur211296/Yala/pull/1656) | Auditoría de widgets de iOS: propuesta de recorte de 15 a 8 | mergeado | `f3b8fe42f` | sí |
| [#1657](https://github.com/jur211296/Yala/pull/1657) | Prueba de widgets retirados: siguen al día, pero la galería los sigue ofreciendo | mergeado | `e97f8f89c` | sí |
| [#1658](https://github.com/jur211296/Yala/pull/1658) | Presupuesto sin tarjeta en vivo, y medir qué widgets hay puestos | mergeado | `a3f85ae40` | sí |
| [#1659](https://github.com/jur211296/Yala/pull/1659) | Widgets: obedecen al ojo de ocultar montos y la curva de Saldo va en proporción | mergeado | `47c6459bf` | sí |
| [#1660](https://github.com/jur211296/Yala/pull/1660) | Widget «Registrar»: uno en lugar de cuatro, y el primero de la galería | mergeado | `e4c2b0012` | sí |
| [#1661](https://github.com/jur211296/Yala/pull/1661) | El abanico del «+» dice el nombre de cada opción y Yala IA deja el círculo blanco | mergeado | `e006e9c31` | sí |
| [#1662](https://github.com/jur211296/Yala/pull/1662) | Widget «En qué gastas»: uno en lugar de los cuatro de categorías | mergeado | `9539108b1` | sí |
| [#1663](https://github.com/jur211296/Yala/pull/1663) | feat(widgets): Gastos suma lo que entró y el neto; «Entradas y salidas» sale de la galería de inicio | mergeado | `c4ddfd5e7` | sí |
| [#1664](https://github.com/jur211296/Yala/pull/1664) | Un monto imposible ya no cierra la app en el Panel ni al guardar una cuenta | mergeado | `87dd4da97` | sí |
| [#1665](https://github.com/jur211296/Yala/pull/1665) | Widgets: Presupuestos y Pagos planificados en pequeño, y la galería de inicio en ocho | mergeado | `6907e9620` | sí |
| [#1666](https://github.com/jur211296/Yala/pull/1666) | Compartido respeta el ojo, el aviso de presupuesto marca lo aproximado y los préstamos con fecha futura mueven su mes | mergeado | `ee4a2fb84` | sí |
| [#1667](https://github.com/jur211296/Yala/pull/1667) | El freno de archivos con claves frena de verdad, y el control de firmas conoce la 2.4 | mergeado | `640d017dd` | sí |
| [#1668](https://github.com/jur211296/Yala/pull/1668) | Las reglas de datos y de diseño llegan enteras, y se corrigen citas a documentos que ya no existen | mergeado | `77b9a3724` | sí |
| [#1669](https://github.com/jur211296/Yala/pull/1669) | Pruebas: las siete apartadas que vencieron vuelven a contar | mergeado | `d8569b67f` | sí |
| [#1670](https://github.com/jur211296/Yala/pull/1670) | Los 811 hallazgos sin revisar, ordenados: 152 siguen vigentes | mergeado | `02bb2a953` | sí |
| [#1671](https://github.com/jur211296/Yala/pull/1671) | El correo del banco se cruza con los gastos de grupo planificados, y «Ciclo» queda alineado | mergeado | `07c49ebd6` | sí |
| [#1672](https://github.com/jur211296/Yala/pull/1672) | Maqueta aprobada: la mascota en la Bandeja vacía, las esperas y los asistentes | mergeado | `99484af4b` | sí |
| [#1673](https://github.com/jur211296/Yala/pull/1673) | Leer bien los PDF de conciliación: texto del PDF, más tiempo y páginas en paralelo | mergeado | `8fae9cae7` | sí |
| [#1674](https://github.com/jur211296/Yala/pull/1674) | El abanico del «+»: cada nombre sale de su botón, con su color | mergeado | `92d40ed9c` | sí |
| [#1675](https://github.com/jur211296/Yala/pull/1675) | Banco de lectura de estados de cuenta densos: conviene quedarse con el modelo de hoy | mergeado | `fdc1d5e49` | sí |
| [#1676](https://github.com/jur211296/Yala/pull/1676) | Una sola tarjeta por pago: con el iPhone bloqueado no se pide App Attest | mergeado | `5baf5046d` | sí |
| [#1677](https://github.com/jur211296/Yala/pull/1677) | Destrabe diario del 22-dic: 19 PR de 2.4 relanzados, con un rojo real arreglado | mergeado | `41e6d237b` | sí |
| [#1678](https://github.com/jur211296/Yala/pull/1678) | fix(bandeja): unir dos gastos limpia las tarjetas, los avisos y el servidor de los dos | mergeado | `db4657a93` | sí |
| [#1679](https://github.com/jur211296/Yala/pull/1679) | La Gota en la Bandeja vacía, al conciliar y en «Empieza con tu último mes» (YAL-725) | mergeado | `274527d38` | sí |
| [#1680](https://github.com/jur211296/Yala/pull/1680) | «¿Son el mismo gasto?»: la conciliación pregunta antes de duplicar | mergeado | `0af0e00ad` | sí |
| [#1681](https://github.com/jur211296/Yala/pull/1681) | La Gota hace las preguntas: una sola forma para la bienvenida, los asistentes y el chat (YAL-726) | mergeado | `1b41b5613` | sí |
| [#1682](https://github.com/jur211296/Yala/pull/1682) | Las compras en cuotas en la conciliación: se leen, se cruzan con interés y se proponen completas | mergeado | `7c324dc47` | sí |
| [#1683](https://github.com/jur211296/Yala/pull/1683) | La Gota en el registro por voz, la foto y el aviso del banco (YAL-727) | mergeado | `51324dd57` | sí |
| [#1684](https://github.com/jur211296/Yala/pull/1684) | Una devolución ya no se guarda como gasto, sale con su signo y no cuenta como ingreso previsto | mergeado | `943846f0d` | sí |
| [#1685](https://github.com/jur211296/Yala/pull/1685) | Grupos, ventas, tarjetas y el Panel dejan de enseñar cifras de dinero equivocadas | mergeado | `ff598ebec` | sí |
| [#1686](https://github.com/jur211296/Yala/pull/1686) | OpenAI: token de dominio en yala-app.pe y descripción del plugin sin «free» | mergeado | `e645005a4` | sí |
| [#1688](https://github.com/jur211296/Yala/pull/1688) | La nocturna vuelve a probar la interfaz: Xcode 27.2 e iOS 27.2 en sus tandas | mergeado | `f76fc5aa1` | sí |
| [#1689](https://github.com/jur211296/Yala/pull/1689) | Conciliación y Bandeja: aviso de signos al revés, «Transferencia», letra grande y tres arreglos más | mergeado | `282e346e3` | sí |
| [#1690](https://github.com/jur211296/Yala/pull/1690) | Lote de pruebas y repo 2.4: cinco pruebas en verde, índice estable y la rama que se subió sola | mergeado | `750a727ce` | sí |
| [#1691](https://github.com/jur211296/Yala/pull/1691) | CI: el relanzado automático reintenta hasta 6 veces cuando GitHub no da máquina | mergeado | `3b6fc83e5` | sí |
| [#1692](https://github.com/jur211296/Yala/pull/1692) | La Gota al entrar a tu cuenta, en iCloud, la nube, la divisa y la invitación (YAL-728) | mergeado | `f8c63fdb6` | sí |
| [#1693](https://github.com/jur211296/Yala/pull/1693) | Lote de dinero 3: repartos de grupo sin conexión, tarjeta en la web, signo en widgets y dos casos del Flujo de caja | mergeado | `0a675f36d` | sí |
| [#1694](https://github.com/jur211296/Yala/pull/1694) | Destrabe diario del 23-dic: dos PR dentro y 13 relanzados | mergeado | `6f116b92d` | sí |
| [#1695](https://github.com/jur211296/Yala/pull/1695) | docs(openai): montador del video demo; la grabación espera un inicio de sesión | abierto | — | no |
| [#1696](https://github.com/jur211296/Yala/pull/1696) | Barrido final de 2.4: puede subir a TestFlight, con un cruce de dos PR por arreglar | mergeado | `f7e68ee74` | sí |
| [#1697](https://github.com/jur211296/Yala/pull/1697) | Cierre de 2.4: los 15 PR abiertos en uno, con el arreglo de #1685 y #1693, y la build 8 | mergeado | `be096d477` | sí |

## Cards de Yala hechas desde la build 7

| Card | Qué es | Cerrada (UTC) |
|---|---|---|
| [YAL-671](https://linear.app/yala-pe/issue/YAL-671) | Auditar instrucciones de Yala para Opus 5.6 (solo propuesta) | 2026-12-21 |
| [YAL-672](https://linear.app/yala-pe/issue/YAL-672) | Limpiar instrucciones de Yala para Opus 5.6 | 2026-12-22 |
| [YAL-615](https://linear.app/yala-pe/issue/YAL-615) | Web: Cuentas, el detalle del registro y el conciliador cuentan las cuotas adela… | 2026-12-22 |
| [YAL-666](https://linear.app/yala-pe/issue/YAL-666) | De noche, el aviso único de Apple Pay y correo suena: que respete el silencio | 2026-12-22 |
| [YAL-660](https://linear.app/yala-pe/issue/YAL-660) | Servidor: mandar la hora de fin de la tarjeta del correo y la marca de tarjeta… | 2026-12-22 |
| [YAL-675](https://linear.app/yala-pe/issue/YAL-675) | Web: «Adelantar cuotas» puede guardar un total menor si una lectura se corta | 2026-12-22 |
| [YAL-126](https://linear.app/yala-pe/issue/YAL-126) | Flujo de caja: el préstamo con persona entra en el total pero sin fila propia | 2026-12-22 |
| [YAL-668](https://linear.app/yala-pe/issue/YAL-668) | Pruebas: el saldo del Panel con guardados seguidos va al límite de sus 8 s en e… | 2026-12-22 |
| [YAL-31](https://linear.app/yala-pe/issue/YAL-31) | Bandeja del iPhone: lo apuntado en Yala web con su propia etiqueta «Yala web» | 2026-12-22 |
| [YAL-667](https://linear.app/yala-pe/issue/YAL-667) | Boleta: tres detalles de la hoja de la línea (pie de porciones, «100 %» y botón… | 2026-12-22 |
| [YAL-617](https://linear.app/yala-pe/issue/YAL-617) | Conciliador en tarjeta: el cierre dice «Saldo en Yala: S/ -584.90» con signo me… | 2026-12-22 |
| [YAL-122](https://linear.app/yala-pe/issue/YAL-122) | Que el Resumen de Estadísticas calcule por tramos sin trabar la pantalla | 2026-12-22 |
| [YAL-123](https://linear.app/yala-pe/issue/YAL-123) | Si dos equipos reponen un gasto de grupo ajeno, aprobarlos lo cuenta doble | 2026-12-22 |
| [YAL-658](https://linear.app/yala-pe/issue/YAL-658) | Pruebas: «Volver a Pro» en el sandbox de StoreKit falla en la suite completa | 2026-12-22 |
| [YAL-659](https://linear.app/yala-pe/issue/YAL-659) | Pruebas: «Editar» de la tarjeta de pago planificado no arranca en el simulador | 2026-12-22 |
| [YAL-640](https://linear.app/yala-pe/issue/YAL-640) | UsageModeUITests: el control «Bus» no sale en el Panel y caen dos casos (tambié… | 2026-12-22 |
| [YAL-677](https://linear.app/yala-pe/issue/YAL-677) | Build 7 · Lote 1: ayuda de widgets internos sin desborde, quitar «Ir a» de Esta… | 2026-12-22 |
| [YAL-679](https://linear.app/yala-pe/issue/YAL-679) | Build 7 · Lote 3: presencia de la mascota en salud financiera, Grupos y resumen… | 2026-12-22 |
| [YAL-680](https://linear.app/yala-pe/issue/YAL-680) | Auditoría de widgets de WidgetKit: cuáles quitar, fusionar y mejorar (propuesta) | 2026-12-22 |
| [YAL-687](https://linear.app/yala-pe/issue/YAL-687) | Probar en un iPhone real que un widget retirado de la galería siga al día | 2026-12-22 |
| [YAL-689](https://linear.app/yala-pe/issue/YAL-689) | Quitar la tarjeta en vivo de presupuesto y medir qué widgets hay puestos | 2026-12-22 |
| [YAL-688](https://linear.app/yala-pe/issue/YAL-688) | Widgets: ocultar los montos con el ojo y dibujar la curva de Saldo en proporción | 2026-12-22 |
| [YAL-690](https://linear.app/yala-pe/issue/YAL-690) | Widget Registrar: juntar los de registro y Últimos registros, y ponerlo primero | 2026-12-22 |
| [YAL-694](https://linear.app/yala-pe/issue/YAL-694) | Poner nombres en el abanico del «+» y quitar el fondo blanco de Yala IA | 2026-12-22 |
| [YAL-691](https://linear.app/yala-pe/issue/YAL-691) | Widget En qué gastas: uno en lugar de los cuatro de categorías | 2026-12-22 |
| [YAL-692](https://linear.app/yala-pe/issue/YAL-692) | Widgets Gastos y Saldo: el neto en Gastos y ocultar «Entradas y salidas» | 2026-12-22 |
| [YAL-696](https://linear.app/yala-pe/issue/YAL-696) | Yala se cierra sola al calcular el gráfico del Panel (YALA-IOS-1H) | 2026-12-22 |
| [YAL-697](https://linear.app/yala-pe/issue/YAL-697) | Yala se cierra sola al guardar una cuenta con saldo inicial (YALA-IOS-1J) | 2026-12-22 |
| [YAL-693](https://linear.app/yala-pe/issue/YAL-693) | Widgets Presupuestos y Pagos en pequeño, y cerrar la galería en 8 | 2026-12-22 |
| [YAL-698](https://linear.app/yala-pe/issue/YAL-698) | Arreglar cinco detalles de la app: montos ocultos en Compartido, aproximados, t… | 2026-12-22 |
| [YAL-699](https://linear.app/yala-pe/issue/YAL-699) | Arreglar el freno de archivos con claves y el control de firmas en 2.4 | 2026-12-22 |
| [YAL-701](https://linear.app/yala-pe/issue/YAL-701) | Partir las dos reglas más largas y corregir referencias a documentos que ya no… | 2026-12-22 |
| [YAL-700](https://linear.app/yala-pe/issue/YAL-700) | Resolver las siete pruebas apartadas que pasaron su plazo de 14 días | 2026-12-22 |
| [YAL-702](https://linear.app/yala-pe/issue/YAL-702) | Ordenar los 779 hallazgos de cierres sin revisar desde el 6-dic | 2026-12-22 |
| [YAL-705](https://linear.app/yala-pe/issue/YAL-705) | Cruce de correo con gastos de grupo planificados y alinear «Ciclo» en Conciliar | 2026-12-22 |
| [YAL-706](https://linear.app/yala-pe/issue/YAL-706) | Maqueta interactiva: estado vacío de Bandeja y mascota en pantallas de espera | 2026-12-22 |
| [YAL-707](https://linear.app/yala-pe/issue/YAL-707) | Leer bien los PDF de conciliación: texto del PDF, más tiempo y páginas en paral… | 2026-12-23 |
| [YAL-710](https://linear.app/yala-pe/issue/YAL-710) | Rediseñar las etiquetas del abanico del «+» con la aprobación de Jürgen | 2026-12-23 |
| [YAL-708](https://linear.app/yala-pe/issue/YAL-708) | Benchmark de modelos para leer páginas densas de estados de cuenta (60+ filas) | 2026-12-23 |
| [YAL-718](https://linear.app/yala-pe/issue/YAL-718) | Destrabe diario del 22-dic: relanzar CI en 19 PRs de 2.4 trabados por runners s… | 2026-12-23 |
| [YAL-716](https://linear.app/yala-pe/issue/YAL-716) | Bandeja: unir gastos limpia todas las tarjetas, avisos y servidor | 2026-12-23 |
| [YAL-725](https://linear.app/yala-pe/issue/YAL-725) | Mascota 1/4: Bandeja vacía, «Conciliar con tu banco» y «Empieza con tu último m… | 2026-12-23 |
| [YAL-515](https://linear.app/yala-pe/issue/YAL-515) | El vigía de PR no resuelve los índices de cobertura de Yala y deja los PR en co… | 2026-12-23 |
| [YAL-712](https://linear.app/yala-pe/issue/YAL-712) | Conciliación inteligente con IA: proponer «¿Son el mismo gasto?» antes de dupli… | 2026-12-23 |
| [YAL-726](https://linear.app/yala-pe/issue/YAL-726) | Mascota 2/4: una pieza común para los asistentes con preguntas y el chat | 2026-12-23 |
| [YAL-715](https://linear.app/yala-pe/issue/YAL-715) | Conciliación de cuotas: leer tablas de cuotas, considerar intereses y proponer… | 2026-12-23 |
| [YAL-727](https://linear.app/yala-pe/issue/YAL-727) | Mascota 3/4: la Gota en voz, foto y aviso del banco | 2026-12-23 |
| [YAL-729](https://linear.app/yala-pe/issue/YAL-729) | Dinero 1/2: editar una devolución la guarda como gasto, y otros casos de devolu… | 2026-12-23 |
| [YAL-730](https://linear.app/yala-pe/issue/YAL-730) | Dinero 2/2: cifras de grupos, ventas, tarjetas y el Panel que pueden salir mal | 2026-12-23 |
| [YAL-731](https://linear.app/yala-pe/issue/YAL-731) | OpenAI: publicar token de dominio en yala-app.pe y limpiar aviso de descripción | 2026-12-23 |
| [YAL-732](https://linear.app/yala-pe/issue/YAL-732) | Lote chico de conciliación y Bandeja: «Claude, ChatGPT o Grok» y 5 arreglos | 2026-12-23 |
| [YAL-733](https://linear.app/yala-pe/issue/YAL-733) | Lote de pruebas y repo 2.4: 5 pruebas inestables, índice y rama subida sola | 2026-12-24 |
| [YAL-713](https://linear.app/yala-pe/issue/YAL-713) | La nocturna no prueba la interfaz desde el 18-dic: el runner se atasca con la i… | 2026-12-24 |
| [YAL-720](https://linear.app/yala-pe/issue/YAL-720) | CI: el relanzado automático solo reintenta una vez cuando GitHub no da máquina… | 2026-12-24 |
| [YAL-728](https://linear.app/yala-pe/issue/YAL-728) | Mascota 4/4: la Gota al entrar a tu cuenta, iCloud, nube, divisa e invitación | 2026-12-24 |
| [YAL-740](https://linear.app/yala-pe/issue/YAL-740) | Lote de dinero 3: repartos de grupo editados sin conexión, estado de cuenta de… | 2026-12-24 |
| [YAL-734](https://linear.app/yala-pe/issue/YAL-734) | Barrido final de Yala 2.4 tras los lotes, la mascota, dinero y cuotas | 2026-12-24 |

Siguen en QA con su código dentro de esta build: YAL-678, YAL-637 y YAL-639 (visto bueno visual), y YAL-714, YAL-646, YAL-649 y YAL-654 (piden un pago real).
