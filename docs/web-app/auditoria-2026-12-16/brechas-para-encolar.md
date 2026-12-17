# Yala web contra la app de iOS: brechas para encolar

Auditoría del 16-dic-2026 sobre `origin/2.4` (`c53e5eea4`). Card YAL-526. No se tocó código.
Mapa visual con capturas: `docs/web-app/auditoria-2026-12-16/index.html` (la misma página que el artifact).

## En corto

- **23 lotes listos**, en orden de impacto, unas 44 h en total. Cada uno toca 15 archivos o menos, solo en `webapp/` y su ticket.
- El mapa tiene 160 filas: **20 hechas, 26 incompletas, 90 que faltan, 19 rotas** y 5 que solo tienen sentido en el iPhone.
- **En esta noche caben 4 o 5**: van de uno en uno (Yala admite una sesión por máquina y la otra es de iOS), a unas 2 h cada uno. Si el carril de iOS termina antes, usa la línea «No choca con» para abrir un segundo.
- **Los dos primeros van en serie y antes que los demás**: arreglan lo roto y dejan la base que evita choques.
- **SQL: dos lotes** (13, 14). La sesión escribe el archivo y su marcha atrás; lo aplica Dan. Sin aplicarlo, la web sigue funcionando.
- **Despliegue: ninguno lo hace la sesión.** Nada se ve en la web hasta que Dan despliegue el Worker. Propuesta: un despliegue a staging por la mañana con todo lo que haya entrado, y producción con el visto bueno de Jürgen.
- **Ningún PR abierto toca `webapp/`** (medido el 16-dic a las 20:50). YAL-516 («Debés») ya está hecha y publicada: se puede cerrar.
- **Fuera de estos lotes hay una cifra que no cuadra** con la app 2.4 (metas y préstamos): primer punto de «No encolar todavía». Pide tu permiso para tocar `shared-core/`.

## Orden

| # | Slug | Qué gana quien usa la web | Horas | SQL | Depende de |
|---|---|---|---|---|---|
| 1 | `web-app-lo-roto-y-base` | Nada se queda colgado ni enseña cifras viejas | 2 h | No | Ninguna |
| 2 | `web-app-direcciones-foco-y-contraste` | El botón Atrás, los enlaces y el teclado funcionan en todas las pantallas | 2 h | No | lo-roto-y-base |
| 3 | `web-app-registros-filtros-y-busqueda` | Filtrar y buscar Registros como en la app | 2 h | No | direcciones-foco-y-contraste |
| 4 | `web-app-estadisticas-periodos-y-categorias` | Estadísticas con todos los períodos, subcategorías y filtros | 2 h | No | registros-filtros-y-busqueda |
| 5 | `web-app-cuotas-prestamos-y-ventas` | Cuotas en Planificación (compras, préstamos del banco y ventas) | 2 h | No | direcciones-foco-y-contraste |
| 6 | `web-app-cuentas-detalle-y-tarjetas` | Abrir una cuenta y ver su detalle, tarjetas y archivadas | 2 h | No | direcciones-foco-y-contraste y registros-filtros-y-busqueda |
| 7 | `web-app-grupos-personas` | «Personas» en Grupos, con lo que debes y te deben a cada una | 2 h | No | direcciones-foco-y-contraste |
| 8 | `web-app-pagos-calendario-y-detalle` | Calendario, detalle e historial de Pagos planificados | 2 h | No | direcciones-foco-y-contraste |
| 9 | `web-app-presupuestos-detalle` | Abrir un presupuesto y ver en qué se fue | 2 h | No | direcciones-foco-y-contraste |
| 10 | `web-app-grupos-detalle-completo` | Ver cada gasto de grupo con su reparto, buscar y leer bien en el celular | 1,5 h | No | grupos-personas |
| 11 | `web-app-preferencias-de-tu-app` | Respeta cómo tienes configurada tu app | 2 h | No | lo-roto-y-base |
| 12 | `web-app-tendencias-y-comparacion` | Tendencias con saldo, agrupación y comparación | 2 h | No | estadisticas-periodos-y-categorias |
| 13 | `web-app-metas` | Metas de ahorro en Planificación | 2 h | Sí (Dan) | cuotas-prestamos-y-ventas |
| 14 | `web-app-bandeja-completa` | La Bandeja dice de dónde viene cada gasto y qué le falta | 2 h | Sí (Dan) | lo-roto-y-base |
| 15 | `web-app-registros-detalle-calendario-y-excel` | Detalle completo del registro, calendario y exportar a Excel | 2 h | No | registros-filtros-y-busqueda |
| 16 | `web-app-panel-widgets` | El Panel con período y las tarjetas que faltan | 2 h | No | tendencias-y-comparacion y preferencias-de-tu-app |
| 17 | `web-app-ajustes-cuentas-categorias-y-pro` | Ajustes con tu plan, tus categorías y la ayuda | 1,5 h | No | direcciones-foco-y-contraste |
| 18 | `web-app-nuevo-registro-rapido` | Nuevo registro más rápido, con divisa y sugerencias | 1,5 h | No | lo-roto-y-base y direcciones-foco-y-contraste |
| 19 | `web-app-reportes-comparativa` | Reportes con la Comparativa | 2 h | No | registros-filtros-y-busqueda |
| 20 | `web-app-grupos-estadisticas-y-resumen` | Estadísticas, presupuesto y resumen para compartir de un grupo | 2 h | No | grupos-detalle-completo |
| 21 | `web-app-salud-financiera` | Salud financiera con su detalle | 2 h | No | panel-widgets y ajustes-cuentas-categorias-y-pro |
| 22 | `web-app-flujo-sankey` | De dónde viene y a dónde va tu dinero (Sankey) | 2 h | No | estadisticas-periodos-y-categorias |
| 23 | `web-app-divisas-y-tasas` | Tus divisas, las tasas y cuánto ganaste o perdiste con el cambio | 1,5 h | No | panel-widgets y ajustes-cuentas-categorias-y-pro |

## Reglas comunes a todos los lotes

Cópialas en cada encargo.

- Base `origin/2.4`, rama y PR en auto-merge. Cada lote nace cuando su dependencia ya entró en `2.4`.
- **Solo lectura.** Ningún lote escribe en la sincronización ni añade operaciones de escritura. Crear y editar sigue en el iPhone, y la pantalla lo dice.
- `shared-core/`, `gateway/`, `mcp/`, `Yala/`, `YalaTests/` y `qa/` se leen y se importan; no se cambian. Un cálculo que falte se porta en `webapp/src/worker/lecturas/`. El núcleo ya exporta casi todo: `loadLookup`, `loadTxInRange`, `loadRates`, `summarize`, `distribution`, `statsPeriods`, `budgetPeriod`, `paymentDatesInMonth`, `convertOn`.
- **Paridad:** los casos salen de los tests de Swift que se citan, con los mismos números. Si una cifra no se puede igualar, se dice en el PR.
- Textos en los 16 idiomas, en el archivo de área que crea el lote 1. El vocabulario es el de la app: buscar la clave en `Yala/**/*.lproj` antes de inventar un texto.
- Sin dependencias nuevas. Gráficas en SVG propio, con tabla equivalente para lectores de pantalla.
- Cada pantalla nueva trae vacío, carga y error con «Reintentar», y se mira en claro y oscuro a 390, 820 y 1280 px.
- Importes y textos buscados nunca van en la dirección ni en el título de la pestaña.
- Si falta una columna o un permiso en la nube, el resto de la pantalla carga.
- Verificar con `npm run typecheck`, `npm test` y `npx vite build` en `webapp/`. El trabajo `webapp` del CI no es requisito para mergear: si no se corre en local, un rojo entra.
- Capturas con el servidor de ejemplo de `docs/web-app/parecida-a-la-app/herramientas/`, copiado al scratchpad. Está fuera del `toca:`: no se commitea ahí.
- Sin simulador, sin cuentas reales y sin desplegar.

## Lotes

### 1. `web-app-lo-roto-y-base`

**Yala web: nada se queda colgado ni enseña cifras viejas** · 2 h

Hoy la Bandeja se queda cargando para siempre si falla la red, Estadísticas puede enseñar las cifras de otro período y el Panel no se actualiza hasta recargar la página. Son los fallos que confunden a cualquiera, y el lote deja además la base para que los demás lotes no choquen.

**Alcance**

- Bandeja: si `/api/bandeja` falla, decirlo y ofrecer «Reintentar» (hoy el esqueleto no se va nunca: `Shell.tsx`, `loadBandeja`). Si hay más de 200 pendientes, decirlo.
- Registros: «Reintentar» al fallar la carga y al fallar «Cargar más», sin perder lo ya cargado.
- Estadísticas: descartar la respuesta de un período que ya no es el elegido (carrera reproducida: con «Este año» elegido salía la cifra del mes pasado).
- Panel, Bandeja y la sección abierta: volver a pedir los datos al volver a la pestaña del navegador (máximo una vez por minuto) y al volver al Panel desde otra sección.
- Grupos: tras guardar un gasto o un pago, recargar también la lista y la cabecera (hoy solo se recarga el detalle). La nota al pie de la lista usa `grp.notaEscribe` si la web puede escribir (cierra el ticket `2026-11-16-web-grupos-nota-lista-dice-usa-tu-iphone`).
- Importes: `parseAmount` pasa a `importe.ts` y rechaza o interpreta bien lo que hoy guarda mal: «0,125» se guarda como 125, «5+5» como 55 y «-20» como 20.
- Nuevo registro: si el Panel aún no cargó o falló, pedir las cuentas al abrir (hoy el selector sale vacío y la divisa cae en soles).
- Ajustes: mensaje propio si falla cerrar una sesión (hoy dice «No se pudo cargar») y no repetir el correo como nombre.
- Avisos del servidor que hoy se tragan: `avisos` e `incompleto` de Panel, Presupuestos y Pagos, en una línea al pie.
- Base para los demás lotes: (a) textos por área en `i18n/areas/<área>.ts`, un solo archivo con los 16 idiomas que no compila si falta uno, y `idiomas.test.ts` los recorre; (b) `worker/rutas.ts`, un registro de rutas de lectura que `app.ts` consulta, para que cada lote añada una línea; (c) cada vista nueva importa su propio `.css`.

**Cómo se sabe que está bien**

- Con cada ruta `/api/*` devolviendo 503, ninguna pantalla se queda en esqueleto: todas ofrecen reintentar.
- Prueba que falla sin el arreglo: dos períodos pedidos seguidos, el primero llega tarde, y manda el último.
- Tras guardar un gasto de grupo, la tarjeta de la lista y la cabecera cambian sin recargar.
- Tabla de casos de importes en la prueba: «1.234,50», «1,234.50», «0,125», «12.345», «-20», «5+5».
- `npm run typecheck` y `npm test` en verde; `areas/comun.ts` con los 16 idiomas.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Inbox/InboxView.swift`, `Yala/App/Logic/FrescuraAlVolver`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** Ninguna. Va primero: los demás usan su base.
- **Filas del mapa que cierra:** Datos al día al volver a la app; Avisos del Panel; Error al cargar; Monto; Cargar con la red caída; Cambiar de período rápido; Lista al día tras guardar; Nota de la lista; Mensaje al cerrar una sesión.

```yaml
toca: webapp/src/client/app/Shell.tsx, webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/Registros.tsx, webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/importe.ts, webapp/src/client/i18n/areas/comun.ts, webapp/src/worker/rutas.ts, webapp/src/worker/app.ts, webapp/test/idiomas.test.ts, webapp/test/arreglos.test.ts, tickets/backlog/2026-12-16-web-app-lo-roto-y-base.md, tickets/done/2026-12-16-web-app-lo-roto-y-base.md
cierre: cierra-sola
esfuerzo: high
```

### 2. `web-app-direcciones-foco-y-contraste`

**Yala web: el botón Atrás, los enlaces y el teclado funcionan en todas las pantallas** · 2 h

Dentro de un grupo en el celular, «Atrás» te saca de Grupos en vez de volver a la lista. Nada que abras tiene enlace propio y todas las pestañas del navegador se llaman «Yala». Los lotes que siguen abren detalles nuevos: necesitan esto antes.

**Alcance**

- Direcciones con detalle: `/grupos/<id>`, `/registros/<id>`, `/presupuestos/<id>`, `/pagos/<id>`, y los filtros y la pestaña en la dirección. Nunca un importe ni un texto buscado.
- Atrás y Adelante cierran y abren el detalle y las hojas; recargar deja en el mismo sitio. Desde ⌘K, cerrar un detalle vuelve a los resultados.
- Título de la pestaña por sección («Registros · Yala»), sin importes.
- Componente único `Hoja.tsx` para todas las hojas: encierra el foco (hoy se escapa tras el sexto tabulador), bloquea el scroll de detrás, Esc cierra solo la de arriba y el foco vuelve al botón que la abrió.
- Celular con teclado abierto: la ✕ de «Nuevo registro» queda a la vista (cierra el ticket `2026-11-16-web-nuevo-registro-con-teclado-esconde-la-x`).
- Contraste AA en lo que axe marcó: píldoras de etiqueta y origen (4,39), «Administra» (3,85), símbolo de divisa pequeño (3,16 y 3,63), pestaña activa del celular (3,66), variación en oscuro (3,56) y «Cerrar» en oscuro (3,71). Carrusel de cuentas alcanzable con el teclado.
- Enlace «Saltar al contenido» y aviso de cambio de sección para lectores de pantalla.

**Cómo se sabe que está bien**

- Recorrido automático: Panel → Grupos → un grupo → Atrás vuelve a la lista de grupos.
- Con una hoja abierta, 20 tabuladores no sacan el foco de ella.
- axe (WCAG 2 A y AA) sin fallos graves en las 15 pantallas, en claro y oscuro, a 390, 820 y 1280 px.
- Las direcciones de hoy siguen abriendo lo mismo (`navegacion.test.ts`).

**Referencia en iOS (solo lectura):** `Yala/App/Models/AppRouter.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-lo-roto-y-base
- **Filas del mapa que cierra:** Atrás y Adelante dentro de una sección; Abrir un detalle por enlace; Volver a los resultados; Contraste; Foco en las hojas; Nuevo registro con teclado en el celular.

```yaml
toca: webapp/src/client/app/navegacion.ts, webapp/src/client/app/Shell.tsx, webapp/src/client/app/Hoja.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/Registros.tsx, webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/Busqueda.tsx, webapp/src/client/app/Bandeja.tsx, webapp/src/client/app.css, webapp/src/client/styles.css, webapp/src/client/i18n/areas/navegacion.ts, webapp/test/navegacion.test.ts, webapp/test/hoja.test.ts, tickets/backlog/2026-12-16-web-app-direcciones-foco-y-contraste.md, tickets/done/2026-12-16-web-app-direcciones-foco-y-contraste.md
cierre: cierra-sola
esfuerzo: high
```

### 3. `web-app-registros-filtros-y-busqueda`

**Yala web: filtrar y buscar Registros como en la app** · 2 h

Registros solo deja elegir tres períodos, una cuenta y una categoría, y busca solo en la nota. En la app hay nueve períodos y diez filtros.

**Alcance**

- Los 9 períodos de la app: esta semana, últimos 7 y 30 días, este mes, mes pasado, este año, año pasado, todo y rango propio, con flechas para ir al anterior y al siguiente. Un módulo `worker/lecturas/periodos.ts` que reutilizarán Estadísticas y los demás lotes, con la zona y el primer día de semana guardados.
- Hoja de filtros: varias cuentas, categorías y subcategorías, etiquetas, tipo (gasto, ingreso, transferencia), necesidad, divisa, importe (mayor, menor, entre), nota, y modo incluir o excluir. Chips con lo aplicado y «Limpiar».
- Buscar en nota, categoría, subcategoría, cuenta, etiqueta e importe, también desde ⌘K.
- «Te queda» y el total de cada día con los filtros puestos (hoy el resumen desaparece al filtrar).
- Filtrar por identificador y no por nombre: dos cuentas o categorías con el mismo nombre no se mezclan. Las archivadas se pueden elegir.
- Búsquedas recientes, guardadas solo en este navegador.
- Arreglo: abrir una subcategoría desde ⌘K filtra la lista, pero el selector dice «Todas las categorías».

**Cómo se sabe que está bien**

- Cada filtro tiene su prueba contra el PostgREST falso, y la combinación de tres filtros también.
- Los límites de los 9 períodos coinciden con los casos de `DetailPeriod` en los tests de Swift, incluido el día 1 a medianoche.
- Con un filtro puesto, «Te queda» es la suma de lo que se ve.
- Exportar CSV respeta los filtros nuevos.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Records/RecordsFiltersView.swift`, `Yala/App/Models/SharedModels.swift (DetailPeriod)`, `Yala/App/Views/Search/GlobalSearchView.swift`, `YalaTests/RecordsFiltersViewModelTests.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-direcciones-foco-y-contraste
- **No choca con:** 5, 6, 12, 13, 16, 18, 19, 21, 22, 23 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Períodos; Filtros; Resumen con filtros; Buscar en todos los campos; Abrir una subcategoría desde la búsqueda; Buscar en todo; Búsquedas recientes y chips de campo.

```yaml
toca: webapp/src/client/app/Registros.tsx, webapp/src/client/app/RegistrosFiltros.tsx, webapp/src/client/app/registros-filtros.css, webapp/src/client/app/Busqueda.tsx, webapp/src/client/app/api.ts, webapp/src/worker/lecturas/periodos.ts, webapp/src/worker/lecturas/registros.ts, webapp/src/worker/data.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/registros.ts, webapp/test/registros-filtros.test.ts, webapp/test/fakes.ts, tickets/backlog/2026-12-16-web-app-registros-filtros-y-busqueda.md, tickets/done/2026-12-16-web-app-registros-filtros-y-busqueda.md
cierre: cierra-sola
esfuerzo: high
```

### 4. `web-app-estadisticas-periodos-y-categorias`

**Yala web: Estadísticas con todos los períodos, subcategorías y filtros** · 2 h

Estadísticas ofrece tres períodos y no deja tocar nada: no se sabe qué hay dentro de una categoría.

**Alcance**

- Los 9 períodos, en Resumen y Distribución, con la comparación alineada de la app.
- Distribución por categoría, subcategoría, etiqueta y necesidad, con Gasto, Ingreso o los dos.
- Tocar una categoría abre su detalle: total, variación, subcategorías y sus registros.
- Filtros por cuenta, etiqueta y necesidad; «Ver solo» y «Ocultar» una categoría.
- Gastos hormiga en Resumen (solo el cálculo por reglas, sin IA).
- Misma «Distribución» en el Panel y aquí: hoy el Panel deja fuera «Sin categoría» y Estadísticas la cuenta.
- El aviso «aproximado» de Tendencias sale de sus propios meses, no del período elegido.

**Cómo se sabe que está bien**

- Casos de `TopSubcategoriesCalculatorTests`, `TagSpendingCalculatorTests` y `AntExpensesCalculatorTests` pasados a vitest con los mismos números.
- La suma de las subcategorías de una categoría es el total de la categoría.
- Con devoluciones, el donut no pasa del 100 %.
- Un período sin datos enseña el vacío, no un error.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Statistics/CategoriesTabView.swift`, `Yala/App/Views/Statistics/StatisticsCategoryDetailView.swift`, `Yala/App/Logic/Calculators/TopSubcategoriesCalculator.swift`, `Yala/App/Logic/Calculators/TagSpendingCalculator.swift`, `Yala/App/Logic/Calculators/AntExpensesCalculator.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-registros-filtros-y-busqueda (usa su módulo de períodos)
- **No choca con:** 5, 7, 10, 13, 15, 17, 18, 19, 20 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Resumen; Períodos; Distribución; Detalle de una categoría y filtros.

```yaml
toca: webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/estadisticas/Distribucion.tsx, webapp/src/client/app/estadisticas/DetalleCategoria.tsx, webapp/src/client/app/estadisticas/estadisticas.css, webapp/src/client/app/estadisticas/tipos.ts, webapp/src/client/app/Panel.tsx, webapp/src/worker/lecturas/estadisticas.ts, webapp/src/worker/lecturas/hormiga.ts, webapp/src/worker/data.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/estadisticas.ts, webapp/test/estadisticas-categorias.test.ts, tickets/backlog/2026-12-16-web-app-estadisticas-periodos-y-categorias.md, tickets/done/2026-12-16-web-app-estadisticas-periodos-y-categorias.md
cierre: cierra-sola
esfuerzo: high
```

### 5. `web-app-cuotas-prestamos-y-ventas`

**Yala web: Cuotas en Planificación (compras, préstamos del banco y ventas)** · 2 h

Cuotas es un apartado entero de Planificación en la 2.4 y en la web no existe. Los datos ya están en la nube y la web ya tiene permiso para leerlos.

**Alcance**

- Segmento «Cuotas» en Planificación, en lectura, con «Compras · Ventas» como la app.
- Compras en cuotas agrupadas por tarjeta: cuota de este mes, cuánto falta, cuota n de N, intereses y terminadas.
- Préstamos del banco: cuota, saldo pendiente y calendario completo de pagos.
- Ventas en cuotas: cobrado, por cobrar este mes, atrasadas y persona.
- Detalle de cada una con su calendario.
- Columnas: `tx_items.installment_*`, `scheduled_payments.loan_*` y `sale_*`. El SQL está aplicado en staging y producción desde el 11-dic (`docs/RUNBOOK-staging-ddl.md`).

**Cómo se sabe que está bien**

- Casos de `CuotasCalculoTests`, `CompraEnCuotasLogicTests`, `PrestamoBancoLogicTests` y `VentaCuotasLogicTests` pasados a vitest con los mismos céntimos.
- Vacío con la explicación de la app y sin botón de crear.
- `/planificacion` abre lo mismo que hoy y `/cuotas` abre el segmento nuevo.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Planning/Cuotas24`, `Yala/App/Views/Planning/VentasEnCuotas24`, `Yala/App/Views/Planning/PrestamoPantalla`, `Yala/App/Logic/Cuotas24`, `Yala/App/Logic/VentasEnCuotas24`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-direcciones-foco-y-contraste
- **No choca con:** 3, 4, 8, 9, 10, 12, 14, 15, 16, 20, 21, 22 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Compras en cuotas; Préstamos del banco y su calendario; Ventas en cuotas.

```yaml
toca: webapp/src/client/app/Cuotas.tsx, webapp/src/client/app/cuotas.css, webapp/src/client/app/navegacion.ts, webapp/src/client/app/Shell.tsx, webapp/src/client/app/icons.tsx, webapp/src/worker/lecturas/cuotas.ts, webapp/src/worker/lecturas/cuotasCalculo.ts, webapp/src/worker/lecturas/ventasCuotas.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/cuotas.ts, webapp/test/cuotas.test.ts, webapp/test/navegacion.test.ts, tickets/backlog/2026-12-16-web-app-cuotas-prestamos-y-ventas.md, tickets/done/2026-12-16-web-app-cuotas-prestamos-y-ventas.md
cierre: cierra-sola
esfuerzo: high
```

### 6. `web-app-cuentas-detalle-y-tarjetas`

**Yala web: abrir una cuenta y ver su detalle, tarjetas y archivadas** · 2 h

Las cuentas del Panel no se pueden tocar. No se ve el detalle, ni el pago de una tarjeta, ni las archivadas, y la suma de lo que se ve puede no cuadrar con «Tu saldo hoy» sin explicación.

**Alcance**

- Tocar una cuenta abre su detalle: saldo, línea de saldo por día, lo gastado y lo recibido en el período, mayores gastos, categorías y sus registros.
- Tarjeta de crédito: límite, disponible, corte, fecha y monto del pago, y sus compras en cuotas si las hay.
- Cuenta de ahorros: TREA y vencimiento del plazo fijo.
- Cuentas con varias divisas (línea principal y sus líneas) agrupadas como en la app.
- Pantalla «Cuentas» con todas, incluidas las archivadas (la web hoy ni las pide) y las que no suman, marcadas.
- «Tu dinero hoy» y «¿Por qué este monto?» con el desglose de qué suma y qué no.

**Cómo se sabe que está bien**

- El saldo del último día de la línea es el de la tarjeta de la cuenta.
- Las que suman, sumadas y convertidas, dan «Tu saldo hoy».
- Casos de `CreditCardStatementLogicTests` pasados a vitest.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift`, `Yala/App/Views/Panel/Sheets/HojaCuentaTarjeta`, `Yala/App/Logic/Calculators/AccountDetailCalculator.swift`, `Yala/App/Logic/CreditCardStatementLogic.swift`, `Yala/App/Views/Panel/InfoSheets/PanelSaldoInfoSheet.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-direcciones-foco-y-contraste y web-app-registros-filtros-y-busqueda
- **No choca con:** 3, 8, 9, 10, 12, 14, 15, 20, 22 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** «Tu saldo hoy» con «?»; Carrusel de cuentas; Lista de cuentas y archivadas; Detalle de una cuenta; Tarjeta: corte, pago y disponible.

```yaml
toca: webapp/src/client/app/Cuentas.tsx, webapp/src/client/app/CuentaDetalle.tsx, webapp/src/client/app/cuentas.css, webapp/src/client/app/Panel.tsx, webapp/src/client/app/navegacion.ts, webapp/src/client/app/Shell.tsx, webapp/src/worker/lecturas/cuentas.ts, webapp/src/worker/lecturas/tarjeta.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/cuentas.ts, webapp/test/cuentas.test.ts, webapp/test/navegacion.test.ts, tickets/backlog/2026-12-16-web-app-cuentas-detalle-y-tarjetas.md, tickets/done/2026-12-16-web-app-cuentas-detalle-y-tarjetas.md
cierre: cierra-sola
esfuerzo: high
```

### 7. `web-app-grupos-personas`

**Yala web: «Personas» en Grupos, con lo que debes y te deben a cada una** · 2 h

En la app, Compartido tiene «Grupos» y «Personas». La web no tiene Personas y, además, enseña a cada persona como si fuera un grupo más.

**Alcance**

- Arreglo: un grupo marcado `is_person` sale de la lista de Grupos, como en la app.
- Segmentos «Grupos | Personas». Cada persona con su neto por divisa sumando todos los grupos, con deudas y liquidadas aparte.
- Misma identidad que la app: dos miembros son la misma persona solo por su cuenta, nunca por el nombre.
- Detalle de persona: neto, desglose por grupo, gastos y pagos con ella, y préstamos (`is_loan`, con su fecha acordada), en lectura.
- Saldar desde la persona usando el pago que la web ya sabe apuntar, grupo por grupo.
- Disponible también para las cuentas «solo Grupos».

**Cómo se sabe que está bien**

- Casos de `CompartidoPersonasLogicTests` y `CompartidoPersonDetailLogicTests` pasados a vitest.
- La suma de los netos de las personas es la de la cabecera de Grupos.
- Con una persona y dos grupos, la lista de Grupos enseña dos.

**Referencia en iOS (solo lectura):** `Yala/App/Logic/Compartido/CompartidoPersonasLogic.swift`, `Yala/App/Views/Compartido/CompartidoPersonDetailView.swift`, `Yala/App/Logic/Prestamos/PrestamosLogic.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-direcciones-foco-y-contraste
- **No choca con:** 4, 8, 9, 12, 15, 16, 21, 22 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Personas mezcladas con los grupos; Pestaña Personas, detalle y préstamos.

```yaml
toca: webapp/src/client/app/Grupos.tsx, webapp/src/client/app/Personas.tsx, webapp/src/client/app/personas.css, webapp/src/client/app/navegacion.ts, webapp/src/client/app/Shell.tsx, webapp/src/worker/groups.ts, webapp/src/worker/lecturas/personas.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/personas.ts, webapp/test/personas.test.ts, webapp/test/fakes.ts, tickets/backlog/2026-12-16-web-app-grupos-personas.md, tickets/done/2026-12-16-web-app-grupos-personas.md
cierre: cierra-sola
esfuerzo: high
```

### 8. `web-app-pagos-calendario-y-detalle`

**Yala web: calendario, detalle e historial de Pagos planificados** · 2 h

La web enseña 30 días hacia delante y nada más: no se ve un mes completo, ni lo ya pagado, ni qué trae cada pago.

**Alcance**

- Selector de mes y vista de calendario con las marcas de la app (pagado, por pagar, vencido, saltado) y su leyenda.
- Filtros Todos, Recurrentes, Suscripciones e Ingresos; pausados y terminados aparte.
- Detalle: monto, cuenta, categoría, frecuencia, próximas fechas, fechas saltadas, aviso, nota y los registros que lo pagaron.
- Vencidos sin pagar del mes, que hoy no salen.
- Totales del mes: por pagar, pagado y por cobrar.
- Arreglo: una suscripción cuyo próximo cobro está saltado puede enseñar una fecha pasada.
- Sin logos de comercio: van en «No encolar todavía».

**Cómo se sabe que está bien**

- Un mes con fechas saltadas, semanales y anuales pinta los mismos días que `ScheduledPaymentDateCalculator`.
- «Pagado» coincide con la regla de `paid.ts` en meses pasados y futuros.
- Ninguna suscripción enseña una fecha anterior a hoy.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Planning/ScheduledPaymentsListView.swift`, `Yala/App/Views/Planning/ScheduledPaymentDetailView.swift`, `Yala/App/Views/Planning/Components/ScheduledPaymentStatusViews.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-direcciones-foco-y-contraste
- **No choca con:** 5, 6, 7, 10, 11, 12, 13, 15, 16, 17, 18, 19, 20, 21, 22, 23 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Mes, calendario y vencidos; Filtros por tipo, pausados y terminados; Detalle e historial de pagos.

```yaml
toca: webapp/src/client/app/Pagos.tsx, webapp/src/client/app/PagosCalendario.tsx, webapp/src/client/app/PagoDetalle.tsx, webapp/src/client/app/pagos.css, webapp/src/worker/lecturas/pagos.ts, webapp/src/worker/paid.ts, webapp/src/worker/data.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/pagos.ts, webapp/test/pagos-calendario.test.ts, tickets/backlog/2026-12-16-web-app-pagos-calendario-y-detalle.md, tickets/done/2026-12-16-web-app-pagos-calendario-y-detalle.md
cierre: cierra-sola
esfuerzo: high
```

### 9. `web-app-presupuestos-detalle`

**Yala web: abrir un presupuesto y ver en qué se fue** · 2 h

Un presupuesto es una tarjeta que no se abre: no se ve qué registros lo componen ni cómo fue el mes pasado.

**Alcance**

- Detalle: gastado, límite, lo que queda por día, línea acumulada del período, desglose por subcategoría y sus registros.
- Períodos anteriores con el selector de la app.
- Gráficas de presupuestos: gastado frente a límite por período.
- Orden y favoritos de la app (`is_favorite`, `favorite_order`) y límite por regla (`limit_rule`).
- Qué cuenta en el presupuesto: cuentas, categorías, etiquetas y si incluye compartidos.
- «Último día» y «Cerrado» con la zona guardada de la persona, no la del navegador.

**Cómo se sabe que está bien**

- La suma del desglose es lo gastado de la tarjeta.
- El período anterior coincide con `budgetPeriod` del núcleo aplicado a esa fecha.
- Con el navegador en otra zona horaria, la etiqueta de días coincide con `dias_restantes`.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Planning/BudgetDetailView.swift`, `Yala/App/Views/Planning/BudgetChartsView.swift`, `Yala/App/ViewModels/BudgetsViewModel.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-direcciones-foco-y-contraste
- **No choca con:** 5, 6, 7, 10, 11, 12, 13, 15, 16, 17, 18, 19, 20, 21, 22, 23 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** «Último día» y «Cerrado»; Detalle, registros y desglose; Gráficas y períodos anteriores; Favoritos y orden.

```yaml
toca: webapp/src/client/app/Presupuestos.tsx, webapp/src/client/app/PresupuestoDetalle.tsx, webapp/src/client/app/presupuestos.css, webapp/src/worker/lecturas/presupuestos.ts, webapp/src/worker/data.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/presupuestos.ts, webapp/test/presupuestos-detalle.test.ts, tickets/backlog/2026-12-16-web-app-presupuestos-detalle.md, tickets/done/2026-12-16-web-app-presupuestos-detalle.md
cierre: cierra-sola
esfuerzo: high
```

### 10. `web-app-grupos-detalle-completo`

**Yala web: ver cada gasto de grupo con su reparto, buscar y leer bien en el celular** · 1,5 h

Un gasto de grupo no se abre: no se sabe cuánto le tocó a cada uno. En el celular, «Por persona» corta las cifras.

**Alcance**

- Detalle de un gasto: quién pagó, cuánto le toca a cada persona, categoría, nota, fecha y si está saldado.
- Buscar dentro del grupo y gastos agrupados por día.
- «Por persona» en el celular: una fila por persona con el saldo a la derecha (cierra el ticket `2026-11-16-web-grupos-por-persona-corta-cifras-en-celular`).
- Archivados en una sección plegable con su contador.
- Avisos del grupo: archivado, pago por confirmar y quién tiene que confirmarlo.
- Pagos con su tipo: préstamo o pago de deuda.

**Cómo se sabe que está bien**

- La suma de las partes es el importe del gasto.
- A 390 px ninguna cifra sale cortada, en los 16 idiomas.
- Buscar «hotel» encuentra el gasto por descripción y por nota.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Groups/GroupExpenseDetailSheet.swift`, `Yala/App/Views/Groups/GroupRecordsView.swift`, PR 1511 (búsqueda dentro de un grupo en iOS, abierto)

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-grupos-personas (mismo archivo `Grupos.tsx` y `groups.ts`)
- **No choca con:** 4, 5, 6, 8, 9, 11, 12, 13, 14, 16, 17, 18, 19, 21, 22, 23 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** «Por persona» en el celular; Detalle de un gasto con su reparto; Buscar dentro de un grupo; Archivados plegables.

```yaml
toca: webapp/src/client/app/Grupos.tsx, webapp/src/client/app/GastoGrupo.tsx, webapp/src/client/app/grupos-detalle.css, webapp/src/client/app/api.ts, webapp/src/worker/groups.ts, webapp/src/client/i18n/areas/grupos.ts, webapp/test/grupos-detalle.test.ts, tickets/backlog/2026-12-16-web-app-grupos-detalle-completo.md, tickets/done/2026-12-16-web-app-grupos-detalle-completo.md
cierre: cierra-sola
esfuerzo: high
```

### 11. `web-app-preferencias-de-tu-app`

**Yala web: respeta cómo tienes configurada tu app** · 2 h

Si en el iPhone quitaste los decimales, escondiste secciones del Panel o usas «Solo gastos», la web lo ignora. Esas preferencias ya están en la nube y la web ya puede leerlas.

**Alcance**

- Ruta `/api/preferencias` con lo que ya sincroniza la app (`PrefSyncKey`): decimales, formato de divisa (código o símbolo), mostrar variaciones, período por defecto, primer día de semana, solo gastos, íconos de color, secciones ocultas y su orden, divisas secundarias y perfil (ícono y estilo).
- Importes con los decimales y el formato elegidos en toda la web, y miles desde cuatro cifras en todos los idiomas, como la app.
- Panel con las secciones en el orden de la app y sin las ocultas.
- «Solo gastos»: sin ingresos ni «Te queda»; el Panel abre con lo gastado.
- Avatar y tarjeta de perfil de la app en la barra y en Ajustes.
- «Solo lectura»: en Ajustes se dice que se cambian en el iPhone.

**Cómo se sabe que está bien**

- Con `decimalPlaces = 0`, ninguna pantalla enseña decimales; el CSV sigue con dos.
- Con «Solo gastos», ninguna pantalla enseña ingresos.
- Sin preferencias guardadas, la web se ve igual que hoy.

**Referencia en iOS (solo lectura):** `Yala/Services/CloudSync/PreferenceMergeLogic.swift`, `Yala/App/Services/AppPreferences.swift`, `Yala/Utils/CurrencyFormattingHelper.swift`, `Yala/App/Models/WidgetType+PanelSection.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-lo-roto-y-base; mejor después de Registros y Estadísticas, porque toca sus archivos
- **No choca con:** 8, 9, 10, 14, 20, 22 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Modo «Solo gastos»; Ocultar y ordenar secciones; Ocultar variaciones; Perfil; Formato, decimales, período y primer día.

```yaml
toca: webapp/src/client/app/preferencias.ts, webapp/src/client/app/format.ts, webapp/src/client/app/Monto.tsx, webapp/src/client/app/Panel.tsx, webapp/src/client/app/Registros.tsx, webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/Shell.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/worker/lecturas/preferencias.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/preferencias.ts, webapp/test/preferencias.test.ts, tickets/backlog/2026-12-16-web-app-preferencias-de-tu-app.md, tickets/done/2026-12-16-web-app-preferencias-de-tu-app.md
cierre: cierra-sola
esfuerzo: high
```

### 12. `web-app-tendencias-y-comparacion`

**Yala web: Tendencias con saldo, agrupación y comparación** · 2 h

Tendencias es una gráfica fija de seis meses. En la app se ve el saldo en el tiempo, se agrupa y se compara con el período anterior.

**Alcance**

- Entradas, salidas y saldo en el tiempo, agrupados por día, semana, mes o año según el período.
- Comparación con el período anterior en la misma gráfica.
- Total, por cuenta y por divisa.
- Gasto por día de la semana.
- Gráficas SVG propias, sin dependencia nueva, con tabla equivalente para lectores de pantalla y cifras al pasar o tocar.
- En el celular, entradas y salidas de cada mes sin cortar (hoy salen con «…»).

**Cómo se sabe que está bien**

- Casos de `BalanceTrendCalculatorTests` y `WeekdaySpendingCalculatorTests` pasados a vitest.
- Las barras de un período suman lo mismo que Resumen.
- A 390 px no hay texto cortado.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Statistics/TrendsTabView.swift`, `Yala/App/Logic/Calculators/BalanceTrendCalculator.swift`, `Yala/App/Logic/Calculators/WeekdaySpendingCalculator.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-estadisticas-periodos-y-categorias
- **No choca con:** 3, 5, 6, 7, 8, 9, 10, 13, 14, 15, 16, 17, 18, 19, 20, 22, 23 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Tendencias; Comparación, por cuenta, por divisa y día de la semana.

```yaml
toca: webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/estadisticas/Tendencias.tsx, webapp/src/client/app/estadisticas/Grafica.tsx, webapp/src/client/app/estadisticas/tendencias.css, webapp/src/worker/lecturas/tendencias.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/tendencias.ts, webapp/test/tendencias.test.ts, tickets/backlog/2026-12-16-web-app-tendencias-y-comparacion.md, tickets/done/2026-12-16-web-app-tendencias-y-comparacion.md
cierre: cierra-sola
esfuerzo: high
```

### 13. `web-app-metas`

**Yala web: Metas de ahorro en Planificación** · 2 h

Metas es el cuarto apartado de Planificación en la 2.4 y en la web no existe.

**Alcance**

- Segmento «Metas», en lectura: lo que llevas, lo que hay sin asignar, cada meta con su barra y cuándo llegas, y las cumplidas.
- Detalle de una meta: cuánto necesitas al mes, de qué cuentas sale y sus movimientos.
- Archivo SQL `web4_01_metas_lectura.sql` y su marcha atrás: permiso de lectura de `savings_goals` para `yala_mcp_reader` con filas propias. **No se aplica en la sesión: lo aplica Dan.**
- Mientras el permiso no esté, el segmento dice que aún no está disponible y el resto de Planificación sigue funcionando.

**Cómo se sabe que está bien**

- Casos de `MetasCalculoTests` y `MetasEntradasTests` pasados a vitest con los mismos céntimos.
- Con la tabla sin permiso (42501), Planificación carga igual.
- El SQL es idempotente, no da escritura y su marcha atrás deja los permisos como estaban.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Planning/Metas24`, `Yala/App/Logic/Metas24/MetasCalculo.swift`, `Yala/App/Logic/Metas24/MetasEntradas.swift`, `qa/cloud/metas_2_4_tables.sql`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** Sí: `web4_01`, lo aplica Dan (staging y producción).
- **Depende de:** web-app-cuotas-prestamos-y-ventas (mismos segmentos de Planificación)
- **No choca con:** 3, 4, 8, 9, 10, 12, 14, 15, 16, 20, 21, 22 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Metas: lista y detalle.

```yaml
toca: webapp/src/client/app/Metas.tsx, webapp/src/client/app/metas.css, webapp/src/client/app/navegacion.ts, webapp/src/client/app/Shell.tsx, webapp/src/client/app/icons.tsx, webapp/src/worker/lecturas/metas.ts, webapp/src/worker/lecturas/metasCalculo.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/metas.ts, webapp/test/metas.test.ts, webapp/supabase/web4_01_metas_lectura.sql, webapp/supabase/web4_01_rollback.sql, tickets/backlog/2026-12-16-web-app-metas.md, tickets/done/2026-12-16-web-app-metas.md
cierre: cierra-sola
esfuerzo: high
```

### 14. `web-app-bandeja-completa`

**Yala web: la Bandeja dice de dónde viene cada gasto y qué le falta** · 2 h

La Bandeja de la web llama «Manual» a lo que trajo tu IA o un estado de cuenta, no separa por tipo ni por día y solo dice «Falta completar».

**Alcance**

- Orígenes que faltan: tu IA (`aiConnector`, con el nombre que trae la evidencia) y estado de cuenta (`bankStatement`). Un origen desconocido no se llama «Manual».
- Filtros Pendientes, De tu IA y Archivados; secciones por la fecha del gasto, como la app (hoy ordena por llegada).
- Qué falta exactamente en cada uno: cuenta, categoría, importe o fecha.
- Detalle de un pendiente en lectura: evidencia, confianza, etiquetas y, si es de grupo, grupo y quién lo apuntó.
- Unidos y posibles duplicados señalados.
- Archivo SQL `web5_01_bandeja_columnas.sql` y su marcha atrás con las columnas que la web no puede leer hoy (`account_ref`, `subcategory_ref`, `tag_refs`, `confidence_*`, `cached_subcategory_icon`, `cached_category_color_hex`, `origin_*`, `join_record_raw`, `split_group_zone_id`). Nunca `raw_text`. **Lo aplica Dan.**
- Sin ese permiso, se pide la lista de columnas de hoy y la Bandeja funciona como ahora.

**Cómo se sabe que está bien**

- Cada caso de `DraftSourceType` tiene etiqueta en los 16 idiomas; una prueba compara las dos listas.
- Con las columnas nuevas sin permiso, la Bandeja carga.
- `raw_text` no aparece en el SQL ni en el código.

**Referencia en iOS (solo lectura):** `Yala/Models/DraftSourceType.swift`, `Yala/App/ViewModels/InboxViewModel.swift`, `Yala/App/Views/Inbox/InboxDraftRowView.swift`, `Yala/App/Logic/InboxDraftSourceName.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** Sí: `web5_01`, lo aplica Dan (staging y producción).
- **Depende de:** web-app-lo-roto-y-base
- **No choca con:** 5, 6, 10, 11, 12, 13, 15, 16, 19, 20, 21, 22, 23 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Lista de pendientes; Origen de cada gasto; Qué falta completar; Detalle, evidencia, unidos y duplicados; Borradores de grupo; Archivados.

```yaml
toca: webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/client/app/bandeja.css, webapp/src/worker/lecturas/bandeja.ts, webapp/src/worker/data.ts, webapp/src/worker/app.ts, webapp/src/client/i18n/areas/bandeja.ts, webapp/test/bandeja.test.ts, webapp/test/fakes.ts, webapp/supabase/web5_01_bandeja_columnas.sql, webapp/supabase/web5_01_rollback.sql, tickets/backlog/2026-12-16-web-app-bandeja-completa.md, tickets/done/2026-12-16-web-app-bandeja-completa.md
cierre: cierra-sola
esfuerzo: high
```

### 15. `web-app-registros-detalle-calendario-y-excel`

**Yala web: detalle completo del registro, calendario y exportar a Excel** · 2 h

El detalle no dice a qué cuenta fue una transferencia ni con qué tasa se convirtió. No hay calendario y solo se exporta a CSV.

**Alcance**

- Detalle: hora, origen y destino de una transferencia, importe en tu divisa y tasa, reparto («Mi parte»), cuotas, pago planificado y meta a la que pertenece.
- Vista calendario del mes con gasto e ingreso por día; tocar un día lo filtra.
- Exportar a Excel (recomendado en la app) o CSV, eligiendo columnas. El `.xlsx` se arma en el navegador, sin dependencia nueva.
- Hasta tres etiquetas por fila y «+N», como la app.
- Total del día con «mi parte» de un gasto de grupo: medir y arreglar (cierra el ticket `2026-11-16-web-gasto-de-grupo-en-el-total-del-dia`).

**Cómo se sabe que está bien**

- El Excel abre en Numbers y Excel con las cabeceras de `TransactionsExportService` y vuelve a entrar por «Importar» de la app.
- El total de un día del calendario es el de la cabecera de ese día.
- Un gasto de grupo pagado por mí entre tres cuenta un tercio en el total, si así lo hace `DailySpendingCalculator`.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Records/TransactionDetailSheet.swift`, `Yala/App/Views/Records/Components/RecordsCalendarView.swift`, `Yala/Utils/TransactionsExportService.swift`, `Yala/App/Logic/ExportRecordsLogic.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-registros-filtros-y-busqueda
- **No choca con:** 4, 5, 6, 7, 8, 9, 12, 13, 14, 16, 17, 18, 19, 21, 22, 23 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Total del día con «mi parte» en gastos de grupo; Vista calendario; Detalle del registro; Exportar.

```yaml
toca: webapp/src/client/app/Registros.tsx, webapp/src/client/app/RegistrosCalendario.tsx, webapp/src/client/app/FilaRegistro.tsx, webapp/src/client/app/registro.ts, webapp/src/client/app/calendario.css, webapp/src/client/app/csv.ts, webapp/src/client/app/xlsx.ts, webapp/src/client/app/api.ts, webapp/src/worker/lecturas/registros.ts, webapp/src/client/i18n/areas/registros-detalle.ts, webapp/test/registros-detalle.test.ts, webapp/test/xlsx.test.ts, tickets/backlog/2026-12-16-web-app-registros-detalle-calendario-y-excel.md, tickets/done/2026-12-16-web-app-registros-detalle-calendario-y-excel.md
cierre: cierra-sola
esfuerzo: high
```

### 16. `web-app-panel-widgets`

**Yala web: el Panel con período y las tarjetas que faltan** · 2 h

El Panel de la web tiene 5 bloques; el de la app, 14 tarjetas en cuatro secciones, con período elegible.

**Alcance**

- Selector de período del Panel con los 9 de la app.
- Tendencias: saldo, entradas y salidas, y gasto por día de la semana.
- Distribución: subcategorías, etiquetas, necesidad y «gasto del mes» por comercio.
- Planificación: próximos tres pagos y presupuestos favoritos, no solo los dos más gastados.
- Filtros del Panel por cuenta, necesidad, etiqueta y divisa, con los de Registros.
- Cada tarjeta lleva a su pantalla con el mismo período. Se cargan al acercarse a ellas, para no hacer lenta la entrada.

**Cómo se sabe que está bien**

- Cada cifra del Panel es la de la pantalla a la que lleva.
- El Panel enseña el saldo antes de que lleguen las tarjetas; si una falla, las demás salen.
- Una cuenta sin datos ve un Panel corto con su explicación, no tarjetas en cero.

**Referencia en iOS (solo lectura):** `Yala/App/Models/WidgetModels.swift`, `Yala/App/Views/Panel/PanelView.swift`, `Yala/App/Logic/GastoDelMes`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-tendencias-y-comparacion y web-app-preferencias-de-tu-app
- **No choca con:** 3, 5, 7, 8, 9, 10, 12, 13, 14, 15, 17, 18, 19, 20, 22 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Selector de período del Panel; Filtros del Panel (cuentas, necesidad, etiquetas, divisas); Tendencias (saldo, entradas y salidas, día de la semana); Distribución (categorías, subcategorías, etiquetas, necesidad, gasto del mes); Planificación del Panel.

```yaml
toca: webapp/src/client/app/Panel.tsx, webapp/src/client/app/panel/Tarjetas.tsx, webapp/src/client/app/panel/panel.css, webapp/src/worker/lecturas/panel.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/panel.ts, webapp/test/panel-tarjetas.test.ts, tickets/backlog/2026-12-16-web-app-panel-widgets.md, tickets/done/2026-12-16-web-app-panel-widgets.md
cierre: cierra-sola
esfuerzo: high
```

### 17. `web-app-ajustes-cuentas-categorias-y-pro`

**Yala web: Ajustes con tu plan, tus categorías y la ayuda** · 1,5 h

Ajustes de la web solo tiene cuenta, sesiones, tema e idioma. No dice si tienes Yala Pro ni enlaza a la ayuda.

**Alcance**

- Yala Pro: si la cuenta es Pro y hasta cuándo, leído de `account_entitlements` en la base D1 que el Worker ya tiene enlazada (`DRAFTS_DB`), solo lectura. Se gestiona en el iPhone.
- Categorías y subcategorías (activas y ocultas) y Etiquetas, en lectura, cada una con enlace a sus registros.
- Ayuda: preguntas frecuentes, contacto, novedades, privacidad y términos, con los enlaces de yala-app.pe en el idioma de la persona.
- Exportar desde Ajustes: lleva a Registros con la hoja de exportar.
- «Más» en el celular con el mismo orden que la app.

**Cómo se sabe que está bien**

- Una cuenta con suscripción vencida sale como gratis.
- El Worker nunca devuelve `original_transaction_id` ni otro dato de la compra.
- Todos los enlaces de ayuda responden 200 en los 16 idiomas.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Profile/ProfileView.swift`, `Yala/App/Views/Settings/CategoriesSettingsListView.swift`, `Yala/App/Views/Settings/TagsSettingsListView.swift`, `gateway/migrations/0002_account_entitlements.sql`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-direcciones-foco-y-contraste
- **No choca con:** 4, 8, 9, 10, 12, 15, 16, 20, 21, 22 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** «Más» con Informes y herramientas; Categorías y etiquetas: verlas; Yala Pro: tu plan; Preguntas, contacto, novedades, privacidad y términos.

```yaml
toca: webapp/src/client/app/Configurar.tsx, webapp/src/client/app/ajustes/Listas.tsx, webapp/src/client/app/ajustes/ajustes.css, webapp/src/client/app/Shell.tsx, webapp/src/client/app/navegacion.ts, webapp/src/worker/lecturas/plan.ts, webapp/src/worker/lecturas/catalogos.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/ajustes.ts, webapp/test/ajustes.test.ts, webapp/test/fakes.ts, tickets/backlog/2026-12-16-web-app-ajustes-cuentas-categorias-y-pro.md, tickets/done/2026-12-16-web-app-ajustes-cuentas-categorias-y-pro.md
cierre: cierra-sola
esfuerzo: high
```

### 18. `web-app-nuevo-registro-rapido`

**Yala web: Nuevo registro más rápido, con divisa y sugerencias** · 1,5 h

Apuntar desde la web obliga a empezar de cero cada vez y no deja elegir la divisa.

**Alcance**

- Hoy, Ayer y Anteayer a un toque.
- Elegir la divisa (54) aunque la cuenta tenga otra.
- Descripciones sugeridas de tus registros, con su categoría y su cuenta.
- Sumar y restar en el monto («12+8,50»).
- Selector de categoría con buscador, íconos y colores en vez de la lista del navegador.
- «Enviar y registrar otro», y atajo de teclado N.
- Arreglo: un borrador con cuenta archivada la conserva y la enseña. El cupo de 30 al día cuenta con el día de la persona, no con UTC (en Lima se reinicia a las 7 p. m.).

**Cómo se sabe que está bien**

- El borrador que llega al iPhone tiene la misma forma que hoy (`drafts.ts` no añade campos).
- Con el teclado se apunta un gasto completo sin ratón.
- El día 30 gastos se aceptan y el 31 se rechaza con su mensaje, con el cambio de día en Lima.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Transactions/NewTransactionView.swift`, `Yala/App/Logic/DescriptionSuggestionLogic.swift`, `Yala/App/Logic/BalanceCalculatorInputLogic.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-lo-roto-y-base y web-app-direcciones-foco-y-contraste
- **No choca con:** 3, 4, 8, 9, 10, 12, 15, 16, 20, 21, 22 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Calculadora en el monto; Fecha con atajos; Divisa y tasa; Descripción con sugerencias; Categoría con buscador; Registrar otro.

```yaml
toca: webapp/src/client/app/Apuntar.tsx, webapp/src/client/app/apuntar/SelectorCategoria.tsx, webapp/src/client/app/apuntar/sugerencias.ts, webapp/src/client/app/apuntar/apuntar.css, webapp/src/client/app/importe.ts, webapp/src/client/app/Shell.tsx, webapp/src/worker/drafts.ts, webapp/src/worker/app.ts, webapp/src/client/i18n/areas/apuntar.ts, webapp/test/apuntar.test.ts, tickets/backlog/2026-12-16-web-app-nuevo-registro-rapido.md, tickets/done/2026-12-16-web-app-nuevo-registro-rapido.md
cierre: cierra-sola
esfuerzo: high
```

### 19. `web-app-reportes-comparativa`

**Yala web: Reportes con la Comparativa** · 2 h

La web no tiene Reportes. En una pantalla grande, la tabla comparativa es donde más luce.

**Alcance**

- Sección «Reportes» en la barra lateral y en «Más».
- Tabla comparativa: agrupar por tipo, categoría, subcategoría, etiqueta, cuenta, divisa y necesidad, con varios niveles y orden elegible.
- Contra el período anterior o el mismo del año pasado, con la diferencia en importe y en porcentaje.
- Resumen neto y descarga en CSV.
- Tabla con cabecera fija en escritorio; en el celular, filas plegables.

**Cómo se sabe que está bien**

- Casos de `PivotTableCalculatorTests` pasados a vitest.
- El total de la tabla es el de Estadísticas en el mismo período.
- La comparación usa el período alineado de `statsPeriods`.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Reports/FinancialReportView.swift`, `Yala/App/Logic/Calculators/PivotTableCalculator.swift`, `Yala/App/Models/ReportModels.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-registros-filtros-y-busqueda
- **No choca con:** 3, 4, 8, 9, 10, 12, 14, 15, 16, 20, 21, 22 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Comparativa.

```yaml
toca: webapp/src/client/app/Reportes.tsx, webapp/src/client/app/reportes.css, webapp/src/client/app/navegacion.ts, webapp/src/client/app/Shell.tsx, webapp/src/client/app/icons.tsx, webapp/src/worker/lecturas/comparativa.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/reportes.ts, webapp/test/comparativa.test.ts, webapp/test/navegacion.test.ts, tickets/backlog/2026-12-16-web-app-reportes-comparativa.md, tickets/done/2026-12-16-web-app-reportes-comparativa.md
cierre: cierra-sola
esfuerzo: high
```

### 20. `web-app-grupos-estadisticas-y-resumen`

**Yala web: estadísticas, presupuesto y resumen para compartir de un grupo** · 2 h

La app tiene una pestaña Estadísticas por grupo, un presupuesto y un resumen para mandar. La web, nada de eso, y los datos ya le llegan.

**Alcance**

- Pestaña «Estadísticas»: total, mi parte, quién hizo más pagos, categorías y por mes, por divisa.
- Presupuesto del grupo en lectura (`budget_limit_amount`): gastado, límite y estado.
- Resumen para compartir como texto e imagen, en tercera persona (nunca «Yo» ni «Me deben»), armado en el navegador.
- Exportar los gastos del grupo a CSV.

**Cómo se sabe que está bien**

- Casos de `GroupStatsViewModelTests`, `GroupBudgetLogicTests` y `GroupShareableSummaryLogicTests` pasados a vitest.
- El total por categorías es el total del grupo.
- El resumen no contiene «Yo», «Me deben» ni sus equivalentes en los 16 idiomas.

**Referencia en iOS (solo lectura):** `Yala/App/Views/Groups/GroupStatsView.swift`, `Yala/App/Logic/GroupBudgetLogic.swift`, `Yala/App/Logic/GroupShareableSummaryLogic.swift`, `Yala/Utils/GroupsExportBuilder.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-grupos-detalle-completo
- **No choca con:** 4, 5, 6, 8, 9, 11, 12, 13, 14, 16, 17, 18, 19, 21, 22, 23 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Estadísticas del grupo; Presupuesto del grupo; Resumen para compartir y exportar.

```yaml
toca: webapp/src/client/app/Grupos.tsx, webapp/src/client/app/GrupoEstadisticas.tsx, webapp/src/client/app/GrupoResumen.tsx, webapp/src/client/app/grupo-estadisticas.css, webapp/src/client/app/api.ts, webapp/src/worker/groups.ts, webapp/src/worker/lecturas/grupoEstadisticas.ts, webapp/src/client/i18n/areas/grupo-estadisticas.ts, webapp/test/grupo-estadisticas.test.ts, tickets/backlog/2026-12-16-web-app-grupos-estadisticas-y-resumen.md, tickets/done/2026-12-16-web-app-grupos-estadisticas-y-resumen.md
cierre: cierra-sola
esfuerzo: high
```

### 21. `web-app-salud-financiera`

**Yala web: Salud financiera con su detalle** · 2 h

La puntuación de salud financiera está en el Panel y en Estadísticas de la app; en la web no existe.

**Alcance**

- Puntuación con su anillo en el Panel y en Resumen.
- Detalle: cada componente con su puntuación, por qué y qué mirar, solo por reglas. La parte con IA queda fuera.
- Estado «aún no hay datos suficientes», con lo que falta.
- La parte Pro se respeta: sin Pro, el mismo recorte que la app.

**Cómo se sabe que está bien**

- Casos de `FinancialScoreCalculatorTests` y `FinancialScoreFewDataAndAlertsTests` pasados a vitest.
- Sin datos suficientes no sale ningún número.

**Referencia en iOS (solo lectura):** `Yala/App/Logic/Calculators/FinancialScoreCalculator.swift`, `Yala/App/Views/Panel/Sheets/SaludFinanciera`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-panel-widgets y web-app-ajustes-cuentas-categorias-y-pro (necesita saber si es Pro)
- **No choca con:** 3, 5, 7, 8, 9, 10, 13, 14, 15, 17, 18, 19, 20, 22 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Salud financiera.

```yaml
toca: webapp/src/client/app/Panel.tsx, webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/SaludFinanciera.tsx, webapp/src/client/app/salud-financiera.css, webapp/src/worker/lecturas/saludFinanciera.ts, webapp/src/worker/lecturas/saludCalculo.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/salud-financiera.ts, webapp/test/salud-financiera.test.ts, tickets/backlog/2026-12-16-web-app-salud-financiera.md, tickets/done/2026-12-16-web-app-salud-financiera.md
cierre: cierra-sola
esfuerzo: high
```

### 22. `web-app-flujo-sankey`

**Yala web: de dónde viene y a dónde va tu dinero (Sankey)** · 2 h

El diagrama de flujo de Distribución es de lo más vistoso de la app y una pantalla grande le va mejor que un teléfono.

**Alcance**

- Vista «Flujo» en Distribución: ingresos → categorías → subcategorías, con «Otros» y lo que queda.
- SVG propio con las reglas de columnas de la app; tocar una banda abre esa categoría.
- En el celular, versión vertical o con desplazamiento.
- Tabla equivalente para lectores de pantalla.

**Cómo se sabe que está bien**

- Casos de `SankeyFlowCalculatorTests`, `SankeyColumnLayoutLogicTests` y `SankeySubcategoriasTests` pasados a vitest.
- Lo que entra a cada nodo es lo que sale.
- Legible a 390 y a 1280 px, en claro y oscuro.

**Referencia en iOS (solo lectura):** `Yala/App/Logic/Calculators/SankeyFlowCalculator.swift`, `Yala/App/Logic/SankeyColumnLayoutLogic.swift`, `Yala/App/Views/Statistics/Sankey/SankeyChartView.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-estadisticas-periodos-y-categorias
- **No choca con:** 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 23 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Flujo (Sankey).

```yaml
toca: webapp/src/client/app/estadisticas/Distribucion.tsx, webapp/src/client/app/estadisticas/Sankey.tsx, webapp/src/client/app/estadisticas/sankey.css, webapp/src/worker/lecturas/sankey.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/sankey.ts, webapp/test/sankey.test.ts, tickets/backlog/2026-12-16-web-app-flujo-sankey.md, tickets/done/2026-12-16-web-app-flujo-sankey.md
cierre: cierra-sola
esfuerzo: high
```

### 23. `web-app-divisas-y-tasas`

**Yala web: tus divisas, las tasas y cuánto ganaste o perdiste con el cambio** · 1,5 h

La web convierte todo a tu divisa y no dice con qué tasa.

**Alcance**

- Divisa preferida, secundarias y tabla de tasas, con su fecha, en Ajustes.
- Tarjeta «Tipo de cambio» en el Panel.
- Ganancia o pérdida cambiaria con su detalle por divisa.
- Por qué una cifra lleva «≈»: qué divisa y qué día no tenían tasa.

**Cómo se sabe que está bien**

- Casos de `FXPnLLogicTests` pasados a vitest.
- La tasa de la tabla es la que usa el saldo del mismo día.
- Una cuenta con una sola divisa no ve la tarjeta.

**Referencia en iOS (solo lectura):** `Yala/App/Logic/FXPnLLogic.swift`, `Yala/App/Views/Settings/ExchangeRatesSheet.swift`, `Yala/App/Views/Panel/Sheets/FXPnLDetailSheet.swift`

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-panel-widgets y web-app-ajustes-cuentas-categorias-y-pro (mismos archivos)
- **No choca con:** 3, 8, 9, 10, 12, 14, 15, 20, 22 (sin contar una línea en `rutas.ts`).
- **Filas del mapa que cierra:** Tipo de cambio y ganancia o pérdida cambiaria; Divisa y tasas.

```yaml
toca: webapp/src/client/app/Divisas.tsx, webapp/src/client/app/divisas.css, webapp/src/client/app/Panel.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/client/app/navegacion.ts, webapp/src/client/app/Shell.tsx, webapp/src/worker/lecturas/divisas.ts, webapp/src/worker/lecturas/cambio.ts, webapp/src/worker/rutas.ts, webapp/src/client/i18n/areas/divisas.ts, webapp/test/divisas.test.ts, tickets/backlog/2026-12-16-web-app-divisas-y-tasas.md, tickets/done/2026-12-16-web-app-divisas-y-tasas.md
cierre: cierra-sola
esfuerzo: high
```

## No encolar todavía

### Cifras de la 2.4 que la web aún no descuenta: lo que sale de una meta y los préstamos con personas

La app ya no cuenta en el presupuesto un gasto hecho con «Usar» de una meta (`BudgetsViewModel.swift:787`) ni trata un préstamo con una persona como gasto o ingreso (`GroupBridgeStatsAdjustment` con `PrestamosEnEstadisticas`). El núcleo compartido no lee `meta_ref` ni `is_loan`, así que la web, el conector y Yala IA dan otra cifra.

**Por qué no:** Card YAL-527. El arreglo va en `shared-core/` y `mcp/test/golden`, fuera de `webapp/`. Es lo primero que recomiendo encolar en cuanto Frank autorice ese `toca:`. Parcharlo solo en la web dejaría mal el conector y Yala IA.

**Filas del mapa:** Cifras con metas y préstamos de la 2.4.

### Registrar, editar, duplicar y borrar de verdad; aprobar la Bandeja; crear cuentas, categorías, etiquetas, presupuestos, pagos, cuotas, metas y favoritos; edición masiva; importar; marcar pagado o saltar; conciliador; borrar datos

Es el lote 4 del plan aprobado: la web como un aparato más de la sincronización.

**Por qué no:** El plan aprobado lo pone en la 3.0, después de cerrar los bugs de la nube. Un cliente de sincronización nuevo puede duplicar o perder datos. Hace falta que Jürgen decida adelantarlo.

**Filas del mapa:** Editar, duplicar, borrar, hacer recurrente; Selección múltiple, edición masiva y duplicados; Importar CSV o Excel y deshacer; Aprobar, editar, descartar, en lote; Crear y editar, con asistente; Crear, editar, marcar pagado, saltar; Crear, mover, usar, cobrar, saldo inicial en cuotas; Conciliador con el estado de cuenta; Crear, editar, ordenar, archivar, borrar; Borrar datos, eliminar cuenta, dónde viven tus datos, modo de uso; Comercios en común y Privacidad IA.

### Grupos: repartos que no son iguales, categoría y nota al crear, editar y borrar gastos, confirmar o rechazar pagos, crear e importar grupos, ajustes, miembros y solicitudes, saldo inicial, archivar, salir, dividir una boleta y reutilizar el enlace de invitación

La web solo tiene permiso para tres operaciones: gasto igual, pago e invitar. Cada apertura de «Invitar» crea un enlace nuevo.

**Por qué no:** Pide funciones SQL nuevas y `gateway/src/web/`, fuera de `webapp/`. Propuesta de dos lotes cuando se autorice: «repartos, categoría y editar o borrar» y «confirmar pagos, crear grupo y miembros». El SQL y el gateway los despliega Dan.

**Filas del mapa:** Repartos por porcentaje, exacto, acciones y líneas; Editar o borrar un gasto, categoría y nota; Confirmar o rechazar un pago; Invitar por enlace; Crear, importar, ajustes, miembros, saldo inicial, salir; Dividir una boleta.

### Reportes › Flujo de caja

Plan por meses con líneas, saldo inicial, horizonte, detalle de mes y gráficas.

**Por qué no:** La web no tiene permiso de lectura sobre `cashflow_plans`, `cashflow_lines` ni `cashflow_overrides` (SQL de Dan), y el motor de la app pasa de 2.300 líneas: son tres lotes, no uno. Conviene después de la Comparativa.

**Filas del mapa:** Flujo de caja.

### Yala IA: chat, voz, adjuntos, temas, observaciones de Estadísticas, «Presupuestos para ti», lectura de la Bandeja con IA y captura de gastos de grupo por foto o voz

El gateway exige App Attest, que un navegador no puede dar, y el cupo y el plan Pro salen de esa sesión.

**Por qué no:** Pide una puerta nueva en el gateway y tiene costo por uso. En el plan aprobado va en la 3.0.

**Filas del mapa:** IA de la Bandeja; «Presupuestos para ti»; Observaciones con IA; Captura con IA, voz y foto; Chat, temas, adjuntos, voz y borradores; Personalización y bienvenida de Yala IA.

### Nuevo registro por voz o foto, transferencias, etiquetas, necesidad, «Mi parte», recurrente y cuotas desde la web

El borrador que recoge el iPhone solo entiende tipo, importe, divisa, descripción, fecha, cuenta y subcategoría.

**Por qué no:** Cada campo nuevo pide cambiar la app de iOS. Voz y foto, además, pasan por el gateway con App Attest.

**Filas del mapa:** Transferencia, etiquetas, necesidad, «Mi parte», recurrente, cuotas; Voz, foto y capturas.

### Registros favoritos, propuestas de pagos que se repiten y el chip «Avisos» de la Bandeja

Elegir un favorito para rellenar «Nuevo registro», ver las propuestas y leer los avisos que junta la app.

**Por qué no:** `favorite_payments` no tiene permiso de lectura (SQL de Dan), las propuestas piden escribir y el chip «Avisos» lo arma el iPhone. Puede ir con el siguiente lote de SQL si Jürgen lo quiere antes.

**Filas del mapa:** Favoritos y su asistente; Chip «Avisos»; Pagos que se repiten (propuestas).

### Pagar Yala Pro en la web y los límites del plan gratuito

Suscribirse, probar y cambiar de plan.

**Por qué no:** Falta elegir procesador de pagos; es el lote 5 del plan, en la 3.0. Los límites (4 cuentas, 3 presupuestos) solo aplican al crear, que la web no hace.

**Filas del mapa:** Suscribirse, prueba y límites.

### La mascota de Yala IA en vacíos, errores y ayuda

La app la está poniendo en todas las pantallas.

**Por qué no:** Los cuatro PR de iOS que la colocan siguen abiertos (1492, 1493, 1494 y 1496). Portar el dibujo antes de que se asienten es hacerlo dos veces.

**Filas del mapa:** Vacío con la mascota; Mascota en la app.

### Logos de comercios, bancos y propios en Pagos planificados

La web pinta el ícono de la categoría.

**Por qué no:** La política de seguridad de la página solo deja imágenes propias. Hay que decidir de dónde se sirven los logos y si el propio viaja a la nube.

**Filas del mapa:** Logos de comercio, banco y propios.

### Personalizar desde la web: secciones del Panel, diseño de tarjetas, tema y pestañas sincronizados, avisos por correo o push, formato y período

La web leerá esas preferencias con el lote de preferencias.

**Por qué no:** Cambiarlas es escribir en la sincronización: va con el lote 4 del plan. Los avisos push de la web no existen hoy.

**Filas del mapa:** Pestañas configurables; Diseño de tarjetas; Cambiar secciones desde la web; Temas Pro y temas sincronizados; Notificaciones.

### Yala web instalable y sin conexión, y dentro de Claude

Ícono en el escritorio o en Android, y abrir sin red.

**Por qué no:** El plan aprobado lo pone en la 3.0. Incrustarla en Claude tiene ticket propio (`yala-web-embeddable-in-claude-with-mcp-apps`).

**Filas del mapa:** Instalable y sin conexión.

### Primeros pasos, crear cuenta o activar la nube desde la web, y unirse a un grupo desde el navegador

La web solo abre cuentas que ya existen.

**Por qué no:** Crear y migrar cuentas toca la nube y el consentimiento. Decisión de producto de Jürgen.

**Filas del mapa:** Bienvenida, crear cuenta, restaurar, activar la nube, consentimiento; Primeros pasos y tutoriales de práctica; Invitación a un grupo abierta en el navegador.

### Lo que ya tiene card: cerrar sesión en el iPhone cierra la web, etiqueta «Yala web» en la Bandeja del iPhone, política de privacidad, guías de yala-app.pe y probar la entrada con Google y con el QR

Son YAL-32, YAL-31, YAL-47, YAL-55 y YAL-37.

**Por qué no:** Tocan iOS, `Web/` o piden la mano de Jürgen. No se duplican. YAL-516 («Debés») ya está hecha y publicada: se puede cerrar.

**Filas del mapa:** Probar la entrada con Google y QR en producción; Cerrar sesión en el iPhone cierra la web; Etiqueta «Yala web» en el iPhone; Política de privacidad de Yala web.

## Mapa de paridad completo

Estado: hecho, incompleto, falta, roto o no aplica (solo iPhone). El número es el lote; «después» es «No encolar todavía».

### Entrada y sesión

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Entrar con Apple o Google | hecho | Con verificación anti-bots, equipo compartido y avisos. | — |
| Entrar con el iPhone por QR | hecho | Código que caduca, Face ID en el iPhone. | — |
| Probar la entrada con Google y QR en producción | incompleto | Falta la prueba de Jürgen. | Después: Lo que ya tiene card |
| Navegadores conectados | hecho | Lista, cerrar uno y cerrar los demás. | — |
| Cerrar sesión en el iPhone cierra la web | falta | Solo la cierra borrar la cuenta. | Después: Lo que ya tiene card |
| Bienvenida, crear cuenta, restaurar, activar la nube, consentimiento | falta | La web solo abre cuentas que ya existen en la nube. | Después: Primeros pasos |
| Primeros pasos y tutoriales de práctica | falta | Nada en la web. | Después: Primeros pasos |
| Invitación a un grupo abierta en el navegador | falta | El enlace lleva a la app; la web no acepta invitaciones. | Después: Primeros pasos |
| Cuenta «solo Grupos» | hecho | Ve Grupos y Ajustes, con su explicación. | — |

### Navegación

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Pestañas y barra lateral | hecho | Panel, Registros, Grupos y Más; barra lateral en escritorio. | — |
| Atrás y Adelante dentro de una sección | roto | Dentro de un grupo, «Atrás» sale de Grupos. | Lote 2 |
| Abrir un detalle por enlace | falta | Ni grupos ni registros tienen dirección propia; la pestaña siempre se llama «Yala». | Lote 2 |
| «Más» con Informes y herramientas | incompleto | Faltan Reportes y herramientas; el orden difiere. | Lote 17 |
| Pestañas configurables | falta | Fijas en la web. | Después: Personalizar desde la web |
| Datos al día al volver a la app | roto | Nada se actualiza hasta recargar la página o cambiar de sección; el Panel, ni así. | Lote 1 |

### Panel

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| «Tu saldo hoy» con «?» | incompleto | Está la cifra; falta «Tu dinero hoy» y el desglose de qué suma. | Lote 6 |
| Selector de período del Panel | falta | Siempre este mes. | Lote 16 |
| Filtros del Panel (cuentas, necesidad, etiquetas, divisas) | falta | Sin filtros. | Lote 16 |
| Modo «Solo gastos» | falta | La web enseña ingresos igual. | Lote 11 |
| Carrusel de cuentas | incompleto | Se ven, pero no se tocan; faltan archivadas y marcar las que no suman. | Lote 6 |
| Diseño de tarjetas | falta | Color e ícono sí; diseño y foto no. | Después: Personalizar desde la web |
| Últimos registros | hecho | Cinco, con la fila de la app. | — |
| Tendencias (saldo, entradas y salidas, día de la semana) | falta | No hay bloque. | Lote 16 |
| Distribución (categorías, subcategorías, etiquetas, necesidad, gasto del mes) | incompleto | Solo las cinco primeras categorías. | Lote 16 |
| Planificación del Panel | incompleto | Total por pagar y dos presupuestos. | Lote 16 |
| Tipo de cambio y ganancia o pérdida cambiaria | falta | No existe. | Lote 23 |
| Salud financiera | falta | No existe. | Lote 21 |
| Ocultar y ordenar secciones | falta | La web ignora lo elegido en la app. | Lote 11 |
| Cambiar secciones desde la web | falta | Escribir preferencias. | Después: Personalizar desde la web |
| Avisos del Panel | falta | La web no enseña ni los que ya manda su servidor. | Lote 1 |
| Ocultar montos | hecho | Ojo y opción al abrir. | — |

### Registros

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Lista por días con total | hecho | De 50 en 50. | — |
| Total del día con «mi parte» en gastos de grupo | incompleto | Puede contar el importe entero; sin medir. | Lote 15 |
| Períodos | incompleto | 3 de 9. | Lote 3 |
| Filtros | incompleto | Cuenta y categoría, de una en una; faltan tipo, necesidad, etiquetas, divisa, importe, subcategoría y excluir. | Lote 3 |
| Resumen con filtros | incompleto | Desaparece al filtrar. | Lote 3 |
| Buscar en todos los campos | incompleto | Solo en la nota. | Lote 3 |
| Abrir una subcategoría desde la búsqueda | roto | Filtra bien, pero el selector dice «Todas las categorías». | Lote 3 |
| Error al cargar | roto | Dice que vuelvas a intentarlo y no hay botón. | Lote 1 |
| Vista calendario | falta | No existe. | Lote 15 |
| Detalle del registro | incompleto | Faltan hora, destino de la transferencia, tasa, reparto, cuotas y pago planificado. | Lote 15 |
| Exportar | incompleto | CSV de ocho columnas; faltan Excel, elegir columnas y grupos. | Lote 15 |
| Editar, duplicar, borrar, hacer recurrente | falta | Solo lectura. | Después: Registrar |
| Selección múltiple, edición masiva y duplicados | falta | Solo lectura. | Después: Registrar |
| Importar CSV o Excel y deshacer | falta | No existe. | Después: Registrar |

### Nuevo registro

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Gasto e ingreso | hecho | Van a la Bandeja del iPhone. | — |
| Monto | roto | «0,125» se guarda como 125, «5+5» como 55 y «-20» como 20. | Lote 1 |
| Calculadora en el monto | falta | No suma. | Lote 18 |
| Fecha con atajos | incompleto | Solo el calendario. | Lote 18 |
| Divisa y tasa | falta | La fija la cuenta. Elegir la divisa entra en el lote; la tasa la pone el iPhone. | Lote 18 |
| Descripción con sugerencias | falta | Campo simple. | Lote 18 |
| Categoría con buscador | incompleto | Lista del navegador y tres sugeridas. | Lote 18 |
| Registrar otro | falta | Se cierra. | Lote 18 |
| Transferencia, etiquetas, necesidad, «Mi parte», recurrente, cuotas | falta | El borrador no los lleva. | Después: Nuevo registro por voz o foto |
| Voz, foto y capturas | falta | Pro en la app. | Después: Nuevo registro por voz o foto |
| Favoritos y su asistente | falta | Sin permiso de lectura. | Después: Registros favoritos |
| Editar o descartar lo que el iPhone no recogió | hecho | Solo existe en la web. | — |

### Búsqueda

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Buscar en todo | incompleto | ⌘K con secciones, cuentas, categorías, presupuestos y notas; faltan etiqueta, importe y necesidad. | Lote 3 |
| Volver a los resultados | roto | Cerrar un registro cierra también la búsqueda. | Lote 2 |
| Búsquedas recientes y chips de campo | falta | No hay. | Lote 3 |

### Bandeja

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Lista de pendientes | incompleto | Sin secciones por día ni filtros; tope de 200 sin aviso. | Lote 14 |
| Origen de cada gasto | roto | Lo de tu IA y lo de un estado de cuenta salen como «Manual». | Lote 14 |
| Qué falta completar | incompleto | Un texto genérico. | Lote 14 |
| Cargar con la red caída | roto | Se queda cargando para siempre. | Lote 1 |
| Detalle, evidencia, unidos y duplicados | falta | Parte pide permiso de lectura nuevo. | Lote 14 |
| Borradores de grupo | incompleto | Solo la etiqueta «Grupo». | Lote 14 |
| Archivados | falta | No se leen. | Lote 14 |
| Chip «Avisos» | falta | La web no lo tiene. | Después: Registros favoritos |
| Aprobar, editar, descartar, en lote | falta | Se hace en el iPhone. | Después: Registrar |
| Etiqueta «Yala web» en el iPhone | falta | Entra como «Automatización». | Después: Lo que ya tiene card |
| IA de la Bandeja | falta | Pide el gateway. | Después: Yala IA |
| Vacío con la mascota | falta | Texto simple. | Después: La mascota de Yala IA en vacíos |

### Planificación · Presupuestos

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Lista con estados | hecho | Excedidos, activos e inactivos. | — |
| «Último día» y «Cerrado» | roto | Usa la zona del navegador y no la guardada; difiere si viajas. | Lote 9 |
| Detalle, registros y desglose | falta | La tarjeta no se abre. | Lote 9 |
| Gráficas y períodos anteriores | falta | No hay. | Lote 9 |
| Favoritos y orden | falta | No se leen. | Lote 9 |
| Crear y editar, con asistente | falta | Escribir. | Después: Registrar |
| «Presupuestos para ti» | falta | IA y Pro. | Después: Yala IA |

### Planificación · Pagos planificados

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Próximos cobros y suscripciones | hecho | 30 días, con «Pagado». | — |
| Mes, calendario y vencidos | falta | No se ve el mes ni lo vencido. | Lote 8 |
| Filtros por tipo, pausados y terminados | falta | No hay. | Lote 8 |
| Detalle e historial de pagos | falta | No se abre. | Lote 8 |
| Logos de comercio, banco y propios | falta | Ícono de la categoría. | Después: Logos de comercios |
| Crear, editar, marcar pagado, saltar | falta | Escribir. | Después: Registrar |
| Pagos que se repiten (propuestas) | falta | No existe. | Después: Registros favoritos |

### Planificación · Cuotas y Metas

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Compras en cuotas | falta | No existe; los datos ya se pueden leer. | Lote 5 |
| Préstamos del banco y su calendario | falta | No existe; los datos ya se pueden leer. | Lote 5 |
| Ventas en cuotas | falta | No existe; los datos ya se pueden leer. | Lote 5 |
| Metas: lista y detalle | falta | Falta el permiso de lectura. | Lote 13 |
| Crear, mover, usar, cobrar, saldo inicial en cuotas | falta | Escribir. | Después: Registrar |

### Estadísticas

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Resumen | incompleto | Neto, medio diario, gasto más alto y top; faltan hormiga y tocar las cifras. | Lote 4 |
| Períodos | incompleto | 3 de 9. | Lote 4 |
| Cambiar de período rápido | roto | Puede quedar la cifra del período anterior. | Lote 1 |
| Distribución | incompleto | Solo categorías, sin abrirlas. | Lote 4 |
| Detalle de una categoría y filtros | falta | No hay. | Lote 4 |
| Flujo (Sankey) | falta | No existe. | Lote 22 |
| Tendencias | incompleto | Seis meses fijos; en el celular se cortan las cifras. | Lote 12 |
| Comparación, por cuenta, por divisa y día de la semana | falta | No hay. | Lote 12 |
| Ocultar variaciones | falta | La web siempre las enseña. | Lote 11 |
| Observaciones con IA | falta | Pro. | Después: Yala IA |
| Cifras con metas y préstamos de la 2.4 | roto | El núcleo compartido no los descuenta. | Después: Cifras de la 2.4 que la web aún no descuenta |

### Reportes

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Comparativa | falta | No existe la sección. | Lote 19 |
| Flujo de caja | falta | Sin permiso de lectura y con motor propio. | Después: Reportes › Flujo de caja |

### Grupos

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Lista, cabecera y tarjetas | hecho | Con las cifras de la app. | — |
| Personas mezcladas con los grupos | roto | Cada persona sale como un grupo más. | Lote 7 |
| Pestaña Personas, detalle y préstamos | falta | No existe. | Lote 7 |
| Saldos: quién debe a quién | hecho | Con «Menos pagos» y una sola divisa. | — |
| «Por persona» en el celular | roto | Corta las cifras. | Lote 10 |
| Detalle de un gasto con su reparto | falta | La fila no se abre. | Lote 10 |
| Buscar dentro de un grupo | falta | En la app, en un PR abierto. | Lote 10 |
| Archivados plegables | incompleto | Salen al final. | Lote 10 |
| Lista al día tras guardar | roto | Solo se actualiza el detalle. | Lote 1 |
| Nota de la lista | roto | Dice «usa tu iPhone» aunque la web ya escribe. | Lote 1 |
| Estadísticas del grupo | falta | Los datos ya llegan. | Lote 20 |
| Presupuesto del grupo | falta | Leerlo sí; fijarlo es escribir. | Lote 20 |
| Resumen para compartir y exportar | falta | No hay. | Lote 20 |
| Nuevo gasto a partes iguales | hecho | Con quién pagó, fecha y divisa del grupo. | — |
| Repartos por porcentaje, exacto, acciones y líneas | falta | Solo partes iguales. | Después: Grupos |
| Editar o borrar un gasto, categoría y nota | falta | No se puede. | Después: Grupos |
| Apuntar un pago | hecho | Parcial o total. | — |
| Confirmar o rechazar un pago | falta | La web deja pendientes y no los puede cerrar. | Después: Grupos |
| Invitar por enlace | incompleto | Funciona, pero cada apertura crea un enlace nuevo. | Después: Grupos |
| Crear, importar, ajustes, miembros, saldo inicial, salir | falta | No se puede. | Después: Grupos |
| Dividir una boleta | falta | Cámara, líneas y propina. | Después: Grupos |
| Captura con IA, voz y foto | falta | Pro. | Después: Yala IA |

### Cuentas, categorías y etiquetas

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Lista de cuentas y archivadas | falta | Solo las del Panel. | Lote 6 |
| Detalle de una cuenta | falta | No se abre. | Lote 6 |
| Tarjeta: corte, pago y disponible | falta | No se ve. | Lote 6 |
| Conciliador con el estado de cuenta | falta | Lee un documento y escribe registros. | Después: Registrar |
| Categorías y etiquetas: verlas | falta | Solo como filtro. | Lote 17 |
| Crear, editar, ordenar, archivar, borrar | falta | Escribir. | Después: Registrar |

### Ajustes y Yala Pro

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Perfil | incompleto | Nombre y correo; falta el avatar y el estilo. | Lote 11 |
| Yala Pro: tu plan | falta | La web no lo dice. | Lote 17 |
| Suscribirse, prueba y límites | falta | Falta el procesador de pagos. | Después: Pagar Yala Pro en la web y los límites del plan gratuito |
| Divisa y tasas | falta | No se ven. | Lote 23 |
| Formato, decimales, período y primer día | falta | La web usa siempre dos decimales. | Lote 11 |
| Tema | hecho | Sistema, claro, oscuro y Liquid Glass. | — |
| Temas Pro y temas sincronizados | falta | Los de la web son de ese navegador. | Después: Personalizar desde la web |
| Idiomas | hecho | Los 16, con «Debés» ya publicado. | — |
| Preguntas, contacto, novedades, privacidad y términos | falta | Sin enlaces de ayuda. | Lote 17 |
| Política de privacidad de Yala web | falta | Falta decir qué guarda la web. | Después: Lo que ya tiene card |
| Mensaje al cerrar una sesión | roto | Si falla, dice «No se pudo cargar». | Lote 1 |
| Notificaciones | falta | La web no avisa. | Después: Personalizar desde la web |
| Integraciones: correo, avisos de apps, tu IA | no aplica | Se montan en el teléfono. | Solo iPhone |
| Borrar datos, eliminar cuenta, dónde viven tus datos, modo de uso | falta | Se hace en el iPhone. | Después: Registrar |
| Comercios en común y Privacidad IA | falta | Permisos que se guardan en el iPhone. | Después: Registrar |

### Yala IA

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Chat, temas, adjuntos, voz y borradores | falta | Sale como «Pronto». | Después: Yala IA |
| Personalización y bienvenida de Yala IA | falta | No existe. | Después: Yala IA |
| Mascota en la app | falta | Cuatro PR de iOS abiertos. | Después: La mascota de Yala IA en vacíos |

### Accesibilidad y diseño adaptable

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Contraste | roto | Siete tipos de texto por debajo de AA. | Lote 2 |
| Foco en las hojas | roto | El tabulador se sale de la hoja abierta. | Lote 2 |
| Nuevo registro con teclado en el celular | roto | La ✕ queda fuera de la vista (ticket del 16-nov, no repetido aquí). | Lote 2 |
| Celular, tableta y escritorio | hecho | Sin desborde horizontal en 390, 820 y 1280 px; celular probado también en 5 idiomas. | — |
| Claro y oscuro | hecho | Sin errores en las 15 pantallas. | — |
| Instalable y sin conexión | falta | Sin manifiesto ni caché. | Después: Yala web instalable y sin conexión |

### Solo en el iPhone

| En la app | Web | Detalle | Destino |
|---|---|---|---|
| Widgets, Siri y Atajos, Apple Pay, Live Activities, Spotlight | no aplica | Funciones del sistema. | Solo iPhone |
| Face ID, permisos e ícono de la app | no aplica | Funciones del sistema. | Solo iPhone |
| iCloud: copia, restaurar y migrar | no aplica | La web es siempre nube. | Solo iPhone |
| Tutoriales de la pantalla de inicio y valorar la app | no aplica | Solo tienen sentido en el teléfono. | Solo iPhone |

## Cómo se midió

- **Leído** en `origin/2.4`: las 14 pantallas de `webapp/src/client`, su Worker, el núcleo compartido y las vistas y lógica de iOS de cada área.
- **Ejecutado** en local, con datos de ejemplo: compilación, las 306 pruebas de `webapp/` en verde, 15 pantallas en claro y oscuro a 390, 820 y 1280 px, y axe (WCAG 2 A y AA).
- **Reproducido**: Bandeja colgada, Registros sin reintento, carrera de Estadísticas, importes mal leídos, «Atrás» en Grupos, foco que se escapa, lista de Grupos sin recargar y Panel sin refrescar.
- **Leído en el código, sin reproducir**: orígenes «Manual», zona horaria de Presupuestos, personas como grupos, suscripción con fecha pasada, metas y préstamos en las cifras.
- **Sin medir**: cuentas reales, staging por dentro y el total del día con gastos de grupo. La comparación con iOS se hizo leyendo, sin compilar la app.

