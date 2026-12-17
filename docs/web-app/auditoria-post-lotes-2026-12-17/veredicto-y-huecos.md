# Yala web después de los 23 lotes: veredicto y huecos

Auditoría del 17-dic-2026 sobre `origin/2.4` (`21870bf10`). Card YAL-555. No se tocó código.
Página visual con capturas: `docs/web-app/auditoria-post-lotes-2026-12-17/index.html`.

## Veredicto

- **Staging: sí, se puede desplegar ya.** Compila, pasa sus pruebas y ninguna pantalla se cae. Sirve para verla con datos reales de prueba.
- **Producción: todavía no.** Antes tienen que entrar los dos primeros lotes de pulido (unas 4 h). Hay cifras que contradicen a la app y pestañas que en el celular salen en blanco.
- **SQL:** `web4_01` (Metas) se puede aplicar. **`web5_01` (Bandeja) no, hasta corregirlo**: le falta un permiso (lote de pulido 2).

Hoy staging y producción sirven la misma página, anterior a los 23 lotes: nada de esto se ve aún.

## En corto

- **Los 23 lotes están mergeados** en `2.4`, con el CI en verde. Ningún PR abierto toca `webapp/`.
- **Funcionan bien 8, incompletos 12, rotos 3.** «Roto» es una cifra falsa o algo que no se puede usar, no que la pantalla se caiga.
- **En `webapp/`:** typecheck en verde, 1,357 pruebas en verde (42 archivos) y `vite build` correcto. Al empezar los lotes eran 306 pruebas.
- **Una advertencia de peso:** lo que se descarga al entrar pasó de 54 a 275 KB comprimidos.
- **Sigue abierta la card YAL-527** (metas y préstamos). Se reprodujo en la web: un gasto de S/ 250 pagado con una meta pone el presupuesto «Salidas» en S/ 373.96 de 250, «Te pasaste». En la app serían S/ 123.96.

## Lo que frena producción

| Qué se ve | Cómo se comprobó | Dónde |
|---|---|---|
| **«Saldo» de Tendencias y del Panel dice +S/ 4,910.74; «Tu saldo hoy», S/ 46,946.40.** Es ingresos menos gastos del período. En la app es el saldo de tus cuentas. | Reproducido | `lecturas/tendencias.ts:206` · `TrendsTabView.swift:1514` |
| **En el celular, dos de las tres pestañas de Estadísticas salen en blanco** (hasta 480 px). Se pueden tocar, pero no se sabe qué son. | Reproducido a 360, 390, 430 y 480 px | `cuotas.css:5-10` con `app.css:2981` |
| **La hoja de Salud pide pagar lo ya pagado** si el período no es «Este mes»: S/ 2,505.06 en vez de 645.10, con el alquiler «vencido». Y «hoy tienes» descuenta lo fechado después. | Reproducido | `lecturas/saludFinanciera.ts:211,272,315` · `SaludFinancieraDetalleCargador.swift:111` |
| **La Comparativa por «Necesidad» ignora la que pusiste a mano.** | Reproducido | `lecturas/comparativa.ts:294` · `PivotTableCalculator.swift:310` |
| **Cerrar la hoja mientras exporta te manda al Panel.** El mismo patrón está en Nuevo registro y en Grupos. | Reproducido en Exportar; el resto, leído | `Registros.tsx:396` |
| **«Unido con…» no saldrá en la Bandeja aunque se aplique `web5_01`**: la función de la vista se queda sin `EXECUTE` para el rol de la web. | Leído; no se ejecutó en Postgres | `web5_01_bandeja_columnas.sql:99` |

## Semáforo por lote

| # | Lote | PR | GitHub | Funciona | Qué se encontró |
|---|---|---|---|---|---|
| 1 | Nada se queda colgado ni enseña cifras viejas (`web-app-lo-roto-y-base`) | [1523](https://github.com/jur211296/Yala/pull/1523) | Mergeado | **Bien** | Las 26 vistas, con la nube caída, ofrecen «Reintentar» (salvo «Más», que no pide datos). Período rápido, importes e idiomas por área, bien. |
| 2 | Atrás, enlaces y teclado en todas las pantallas (`web-app-direcciones-foco-y-contraste`) | [1525](https://github.com/jur211296/Yala/pull/1525) | Mergeado | **Incompleto** | Grupos, Registros y detalles: bien, y 30 tabuladores no salen de la hoja. En la Bandeja, Atrás cierra todo en vez de volver a la lista. Quedan dos textos por debajo de 4,5:1 en Pagos. |
| 3 | Filtrar y buscar Registros como en la app (`web-app-registros-filtros-y-busqueda`) | [1527](https://github.com/jur211296/Yala/pull/1527) | Mergeado | **Bien** | Los nueve períodos y los filtros coinciden con la app; el filtro sobrevive a recargar. Remates: ⌘K no abre el presupuesto elegido. |
| 4 | Estadísticas con todos los períodos y filtros (`web-app-estadisticas-periodos-y-categorias`) | [1528](https://github.com/jur211296/Yala/pull/1528) | Mergeado | **Incompleto** | Las cifras cuadran entre Resumen, Distribución y Comparativa. Falta el selector «Mes / Año» de la comparación, y el enlace de Estadísticas no lleva período ni filtros. |
| 5 | Cuotas en Planificación (`web-app-cuotas-prestamos-y-ventas`) | [1529](https://github.com/jur211296/Yala/pull/1529) | Mergeado | **Roto** | Su cálculo es el de la app, pero su estilo vació las pestañas de Estadísticas en el celular, y las ventas dicen «Sin persona» aunque la tengan. |
| 6 | Abrir una cuenta, tarjetas y archivadas (`web-app-cuentas-detalle-y-tarjetas`) | [1530](https://github.com/jur211296/Yala/pull/1530) | Mergeado | **Bien** | Saldo, ciclo de la tarjeta, cuotas y «¿Por qué este monto?» cuadran. «Grupos en el total» depende de las preferencias (lote 11). |
| 7 | Personas en Grupos (`web-app-grupos-personas`) | [1531](https://github.com/jur211296/Yala/pull/1531) | Mergeado | **Incompleto** | Netos, préstamos y saldar, bien. Un gasto no se abre desde la persona y su cifra no suma lo que te debe por una venta en cuotas. |
| 8 | Calendario y detalle de Pagos (`web-app-pagos-calendario-y-detalle`) | [1533](https://github.com/jur211296/Yala/pull/1533) | Mergeado | **Incompleto** | Fechas, estados y totales, como la app. En el celular la página se desborda de lado (7 px en español, 42 en portugués) y hay dos contrastes bajos. |
| 9 | Abrir un presupuesto (`web-app-presupuestos-detalle`) | [1535](https://github.com/jur211296/Yala/pull/1535) | Mergeado | **Incompleto** | Detalle, cupo e historial, bien. El límite «según lo que ganas» usa el monto escrito y la lista no lo avisa; el 75 % y el 100 % no se nombran como en la app. |
| 10 | Cada gasto de grupo con su reparto (`web-app-grupos-detalle-completo`) | [1536](https://github.com/jur211296/Yala/pull/1536) | Mergeado | **Incompleto** | Reparto, días, archivados y avisos, bien. Buscar no encuentra importes ni pagos, y «Saldar» sale con quien ya dejó el grupo. |
| 11 | Respeta cómo tienes configurada tu app (`web-app-preferencias-de-tu-app`) | [1537](https://github.com/jur211296/Yala/pull/1537) | Mergeado | **Incompleto** | Decimales, formato, período y primer día, bien. Ocultar Pagos o Presupuestos no hace nada, «Solo gastos» no llega a Cuentas, y los tres interruptores de Grupos se ignoran. |
| 12 | Tendencias con saldo y comparación (`web-app-tendencias-y-comparacion`) | [1538](https://github.com/jur211296/Yala/pull/1538) | Mergeado | **Roto** | «Saldo» enseña ingresos menos gastos del período, no el dinero que hay. Sale también en el Panel, al lado de «Tu saldo hoy». |
| 13 | Metas de ahorro (`web-app-metas`) | [1539](https://github.com/jur211296/Yala/pull/1539) | Mergeado | **Bien** | Port fiel y aguanta sin el permiso. Falta aplicar su SQL. |
| 14 | De dónde viene cada gasto y qué le falta (`web-app-bandeja-completa`) | [1540](https://github.com/jur211296/Yala/pull/1540) | Mergeado | **Incompleto** | Orden, filtros y qué falta, bien. Los importes pueden salir sin moneda y su SQL deja sin permiso la parte de «Unido con…». |
| 15 | Detalle, calendario y Excel (`web-app-registros-detalle-calendario-y-excel`) | [1541](https://github.com/jur211296/Yala/pull/1541) | Mergeado | **Incompleto** | Cifras correctas. Cerrar la hoja mientras exporta te manda al Panel, y el detalle abierto no se actualiza hasta recargar. |
| 16 | El Panel con período y tarjetas (`web-app-panel-widgets`) | [1543](https://github.com/jur211296/Yala/pull/1543) | Mergeado | **Incompleto** | Cada tarjeta cuadra con su pantalla. «Últimos registros» no sigue el período ni los filtros, y «Tipo de cambio» sale a quien lo tiene oculto. |
| 17 | Ajustes con tu plan y la ayuda (`web-app-ajustes-cuentas-categorias-y-pro`) | [1544](https://github.com/jur211296/Yala/pull/1544) | Mergeado | **Bien** | Plan, categorías, etiquetas, ayuda y exportar cumplen. No viaja ningún dato de la compra. |
| 18 | Nuevo registro más rápido (`web-app-nuevo-registro-rapido`) | [1546](https://github.com/jur211296/Yala/pull/1546) | Mergeado | **Bien** | Tecla N, sumas, 54 monedas, sugerencias y cupo por tu zona: bien. El borrador llega con la forma de siempre. |
| 19 | Reportes con la Comparativa (`web-app-reportes-comparativa`) | [1547](https://github.com/jur211296/Yala/pull/1547) | Mergeado | **Incompleto** | Totales iguales a Estadísticas. El nivel «Necesidad» reparte mal lo que marcaste a mano. Sin hoja de filtros. |
| 20 | Estadísticas y resumen de un grupo (`web-app-grupos-estadisticas-y-resumen`) | [1548](https://github.com/jur211296/Yala/pull/1548) | Mergeado | **Bien** | Cálculos iguales y resumen en tercera persona. El CSV sale del más nuevo al más viejo, al revés que la app. |
| 21 | Salud financiera con su detalle (`web-app-salud-financiera`) | [1549](https://github.com/jur211296/Yala/pull/1549) | Mergeado | **Roto** | La nota es la de la app. La hoja da por vencido lo que ya pagaste si el período no es «Este mes». |
| 22 | De dónde viene y a dónde va tu dinero (`web-app-flujo-sankey`) | [1550](https://github.com/jur211296/Yala/pull/1550) | Mergeado | **Incompleto** | Cálculo fiel. Con «Ver solo Hogar», arriba dice S/ 1,920 y el flujo de abajo S/ 3,429, sin explicarlo. |
| 23 | Tus divisas y las tasas (`web-app-divisas-y-tasas`) | [1551](https://github.com/jur211296/Yala/pull/1551) | Mergeado | **Bien** | Tasas, ganancia cambiaria y «≈», como la app. Su tarjeta está en Tendencias y en la app es de Herramientas. |

## Semáforo por pantalla

| Pantalla | Estado | Qué se encontró |
|---|---|---|
| Entrar | **Bien** | Apple, Google y QR a la vista, en celular y escritorio. No se entró con cuentas reales. |
| Barra lateral y «Más» | **Bien** | Orden de la app, con Reportes. Solo falta Yala IA («Pronto»), que es posterior. |
| Panel | **Roto** | «Saldo» +S/ 4,910.74 junto a «Tu saldo hoy» S/ 46,946.40. «Últimos registros» no sigue el período. |
| Salud financiera (hoja) | **Roto** | Con «Últimos 7 días» pide pagar S/ 2,505.06; con «Este mes», S/ 645.10. Lo pagado sale vencido. |
| Registros | **Bien** | Lista, filtros, calendario y totales por día. |
| Detalle del registro | **Incompleto** | No se refresca al volver a la pestaña; si falla, no lo dice. |
| Exportar | **Incompleto** | Excel y CSV bien; cerrar la hoja a medias te saca al Panel. |
| Nuevo registro | **Bien** | Se completa solo con el teclado. |
| Buscar (⌘K) | **Incompleto** | Vuelve a los resultados al cerrar; un presupuesto abre la lista, no el suyo. |
| Bandeja | **Incompleto** | Importes sin moneda y Atrás que cierra todo. Archivados, bien. |
| Cuentas y detalle | **Bien** | Tarjeta en tres partes, plazo fijo y archivadas. En «Solo gastos» sigue el saldo. |
| Planificación · Presupuestos | **Incompleto** | Regla del límite sin avisar en la lista; umbrales distintos a los de la app. |
| Planificación · Pagos | **Incompleto** | Cifras bien; se desborda de lado en el celular y tiene contraste bajo. |
| Planificación · Cuotas | **Incompleto** | Compras y préstamos bien; las ventas no dicen el comprador. |
| Planificación · Metas | **Bien** | Lista, detalle y proyección. Sin permiso dice «Metas aún no está en la web». |
| Estadísticas · Resumen | **Roto** | En el celular, las otras dos pestañas salen en blanco. Las cifras, bien. |
| Estadísticas · Distribución | **Incompleto** | Reparto y detalle bien; el flujo contradice a «Ver solo». |
| Estadísticas · Tendencias | **Roto** | «Saldo» no es el saldo. Entradas, salidas y día de la semana, bien. |
| Reportes · Comparativa | **Incompleto** | «Necesidad» reparte mal lo marcado a mano; la columna % se corta 10 px a 390 px. |
| Grupos: lista y detalle | **Incompleto** | Saldos, reparto y avisos bien; buscar no mira importes ni pagos. |
| Grupo · Estadísticas y resumen | **Bien** | Presupuesto, categorías, «¿Quién puso más?» y resumen. |
| Personas | **Incompleto** | Neto, préstamos y saldar bien; los gastos no se abren. |
| Nuevo gasto, saldar e invitar | **Bien** | Las tres escrituras siguen como estaban. Solo se abrió la hoja y se leyó el código. |
| Ajustes | **Bien** | Plan, personalización, moneda, ayuda y sesiones. |
| Cuenta «solo Grupos» | **Bien** | Grupos y Ajustes; en lo demás explica qué falta. |

## Transversal

| Qué | Estado | Resultado |
|---|---|---|
| Error y «Reintentar» | Bien | Con todas las lecturas en 503, 25 de 26 vistas ofrecen «Reintentar»; la otra es «Más», que no pide datos. |
| Vacíos | Bien | Una cuenta sin nada ve su explicación en todas; ninguna enseña un error. |
| Sin los permisos de SQL | Bien | Metas dice que aún no está en la web y la Bandeja carga con menos detalle. |
| Contraste y accesibilidad | Incompleto | axe (WCAG 2 A y AA) en 26 vistas, claro y oscuro, a 390, 820 y 1280 px: solo falla Pagos, con dos contrastes (4,38 y 3,77). No mide las pestañas en blanco. |
| Celular y escritorio | Incompleto | Se desborda de lado solo Pagos, a 390 px. A 820 y 1280 px, ninguna. |
| Idiomas | Incompleto | 16 idiomas con todas las claves y sin español suelto. «Debés» está. Quedan textos en «tú» en es-AR y trato mezclado en pt-PT y francés. |
| Oscuro | Bien | Sin errores de consola ni textos perdidos. |
| Peso | Incompleto | 275 KB comprimidos al entrar (54 antes). `vite build` avisa de un bloque de 928 KB. |
| Dependencias | Bien | 0 fallos conocidos en lo que se publica; 9 en herramientas de desarrollo, 3 críticos. |

## Lotes de pulido, en orden de prioridad

Reglas comunes: las de `docs/web-app/auditoria-2026-12-16/brechas-para-encolar.md` (solo lectura, sin tocar `shared-core/` ni iOS, 16 idiomas, typecheck, pruebas y build en local). Van de uno en uno: comparten archivos. Además, los dos primeros traen la prueba que falla sin el arreglo. Todos piden desplegar el Worker, que es de Dan.

| # | Slug | Horas | ¿Frena producción? | SQL |
|---|---|---|---|---|
| 1 | `web-app-pulido-cifras-y-pestanas` | 2 h | **Sí** | No |
| 2 | `web-app-pulido-bandeja-y-cierres` | 2 h | **Sí** | Sí: corrige `web5_01`; lo aplica Dan |
| 3 | `web-app-pulido-preferencias-completas` | 2 h | No | No |
| 4 | `web-app-pulido-presupuestos-cuotas-y-pagos` | 2 h | No | No |
| 5 | `web-app-pulido-estadisticas-comparacion` | 2 h | No | No |
| 6 | `web-app-pulido-grupos-y-personas` | 1,5 h | No | No |
| 7 | `web-app-pulido-textos-y-remates` | 1,5 h | No | No |
| 8 | `web-app-pulido-peso-de-la-pagina` | 1,5 h | No | No |

### 1. `web-app-pulido-cifras-y-pestanas`

**Yala web: las cifras que contradicen a tu app y las pestañas en blanco** · 2 h

Hoy «Saldo» dice S/ 4,910 donde hay S/ 46,946, la hoja de salud pide pagar lo que ya pagaste y, en el celular, dos de las tres pestañas de Estadísticas no tienen nombre ni ícono.

**Alcance**

- Pestañas: `cuotas.css` oculta los íconos de cualquier `.psegs` con tres hijos hasta 480 px, y `app.css` ya ocultaba el nombre de las no elegidas. Limitar la regla de Cuotas (y la de `metas.css`) a Planificación.
- Tendencias › Saldo, también en el Panel: el saldo vivo de las cuentas, con historial, saldo inicial y transferencias, como `StatisticsViewModel` y `TrendsTabView`. El neto del período puede seguir, con su nombre.
- Hoja de Salud: lo pagado se busca en el mes natural y no en el período elegido; «hoy tienes» es el dinero de hoy, sin lo fechado después. Quitar el punto doble («2 dic..»).
- Comparativa › Necesidad: usar `effectiveNeed` (la puesta a mano manda), como `PivotTableCalculator`.

**Cómo se sabe que está bien**

- A 360, 390 y 480 px, las tres pestañas de Estadísticas se distinguen.
- El último punto de «Saldo» es «Tu saldo hoy», en el Panel y en Tendencias.
- Un alquiler pagado el día 2 no sale vencido en ninguno de los nueve períodos.
- Un gasto «opcional» marcado «esencial» a mano cuenta como esencial en la Comparativa.

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** Ninguna.

```yaml
toca: webapp/src/client/app/cuotas.css, webapp/src/client/app/metas.css, webapp/src/client/app/estadisticas/Tendencias.tsx, webapp/src/client/app/panel/Tarjetas.tsx, webapp/src/client/app/SaludFinanciera.tsx, webapp/src/worker/lecturas/tendencias.ts, webapp/src/worker/lecturas/saludFinanciera.ts, webapp/src/worker/lecturas/comparativa.ts, webapp/src/client/i18n/areas/tendencias.ts, webapp/src/client/i18n/areas/salud-financiera.ts, webapp/test/tendencias.test.ts, webapp/test/salud-financiera.test.ts, webapp/test/comparativa.test.ts, tickets/backlog/2026-12-17-web-app-pulido-cifras-y-pestanas.md, tickets/done/2026-12-17-web-app-pulido-cifras-y-pestanas.md
cierre: cierra-sola
esfuerzo: high
```

### 2. `web-app-pulido-bandeja-y-cierres`

**Yala web: la Bandeja con su moneda, y cerrar una hoja no te saca de donde estás** · 2 h

Si cierras la hoja mientras exporta, la web te lleva al Panel. En la Bandeja, los importes pueden salir sin moneda y Atrás la cierra entera. Y «Unido con…» no saldría nunca, aunque se aplique su SQL.

**Alcance**

- `web5_01_bandeja_columnas.sql`: dar `EXECUTE` de `yala_web_fuentes_unidas(text)` a `yala_mcp_reader` y comprobarlo con `has_function_privilege`. La marcha atrás, igual. **Va antes de que Dan lo aplique.**
- Un cierre que llega tarde (exportar, enviar, gasto, pago) solo cierra su propia hoja; si ya no está, no toca el historial.
- Bandeja: moneda, cuenta e ícono desde `account_ref` y `subcategory_ref` cuando faltan los guardados, como `InboxDraft.swift`.
- El detalle de un pendiente entra en el historial: Atrás y Esc vuelven a la lista. Sin fecha, no se enseña la de llegada como «Fecha».

**Cómo se sabe que está bien**

- Exportar, Esc antes de terminar y esperar: sigues en Registros.
- Un pendiente de Apple Pay en una cuenta en dólares sale con «$».
- Bandeja → un gasto → Atrás enseña la lista.
- El SQL falla al aplicarse si el rol no puede ejecutar la función.

- **Despliegue:** Sí, del Worker (Dan). **SQL:** Sí: corrige `web5_01`; lo aplica Dan.
- **Depende de:** Ninguna.

```yaml
toca: webapp/supabase/web5_01_bandeja_columnas.sql, webapp/supabase/web5_01_rollback.sql, webapp/src/client/app/navegacion.ts, webapp/src/client/app/Registros.tsx, webapp/src/client/app/Shell.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/Personas.tsx, webapp/src/client/app/Bandeja.tsx, webapp/src/client/app/BandejaDetalle.tsx, webapp/src/worker/lecturas/bandeja.ts, webapp/test/navegacion.test.ts, webapp/test/bandeja.test.ts, tickets/backlog/2026-12-17-web-app-pulido-bandeja-y-cierres.md, tickets/done/2026-12-17-web-app-pulido-bandeja-y-cierres.md
cierre: cierra-sola
esfuerzo: high
```

### 3. `web-app-pulido-preferencias-completas`

**Yala web: respeta también lo que ocultaste y tus interruptores de Grupos** · 2 h

Quien eligió dejar Grupos fuera de sus cuentas ve otro saldo y otros gastos que en su iPhone. Ocultar Pagos o Presupuestos en la app no cambia nada en la web.

**Alcance**

- Leer `includeGroupsInPanelTotal`, `includeGroupTransactionsInStats` e `includeGroupTransactionsInFeed` y aplicarlos en saldo, Estadísticas (y lo que usa `filasDe`) y Registros.
- Ocultas y orden de Planificación con las claves reales de la app (`pagos_planificados`, `presupuestos`), y las de Tendencias (`panelTendenciasHidden`, `panelTendenciasOrder`).
- «Tipo de cambio» sigue a la sección Herramientas, que nace oculta.
- «Solo gastos»: la cifra grande sigue el período y las cuentas del Panel enseñan lo gastado.
- «Últimos registros» sigue el período y los filtros del Panel.
- Una lectura fallida de preferencias no borra las buenas.

**Cómo se sabe que está bien**

- Con los tres interruptores apagados, saldo, gasto y lista son los de la app.
- Las pruebas usan los valores de `WidgetType`, no nombres propios.
- Con un fallo pasajero, los decimales elegidos se quedan.

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-pulido-cifras-y-pestanas (comparten `panel/Tarjetas.tsx`).

```yaml
toca: webapp/src/worker/lecturas/preferencias.ts, webapp/src/worker/lecturas/estadisticas.ts, webapp/src/worker/lecturas/registros.ts, webapp/src/worker/lecturas/cuentas.ts, webapp/src/worker/data.ts, webapp/src/client/app/preferencias.ts, webapp/src/client/app/Panel.tsx, webapp/src/client/app/Shell.tsx, webapp/src/client/app/panel/Tarjetas.tsx, webapp/test/preferencias.test.ts, webapp/test/panel-tarjetas.test.ts, webapp/test/registros-filtros.test.ts, tickets/backlog/2026-12-17-web-app-pulido-preferencias-completas.md, tickets/done/2026-12-17-web-app-pulido-preferencias-completas.md
cierre: cierra-sola
esfuerzo: high
```

### 4. `web-app-pulido-presupuestos-cuotas-y-pagos`

**Yala web: presupuestos con las palabras de la app, y Pagos que cabe en el celular** · 2 h

Un presupuesto «20 % de lo que ganas» enseña otro límite sin decirlo. Una venta a Diego dice «Sin persona». Pagos se mueve de lado en el teléfono.

**Alcance**

- Avisar en la lista y en el Panel cuando el límite sale de una regla, y calcular «según lo que gastas». «Según lo que ganas» necesita los ingresos fijos del Flujo de caja: solo el aviso.
- Estados de la app: «En el límite» desde el 80 %, «Llegaste al límite» al 100 % justo, en Activos.
- Período cerrado: «Te sobró»; los mismos días arriba y en el cupo; ícono desde sus subcategorías.
- Ventas en cuotas: nombre del comprador, resuelto en el servidor desde su grupo de persona.
- Pagos: sin desborde a 390 px en los 16 idiomas y contraste de 4,5:1 en «hoy» y «Vencido».

**Cómo se sabe que está bien**

- Al 78 % no hay aviso; al 100 % justo, «Llegaste al límite».
- La venta de prueba dice «Diego».
- axe sin fallos en Pagos, claro y oscuro.

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-pulido-preferencias-completas (comparten `panel/Tarjetas.tsx`).

```yaml
toca: webapp/src/worker/lecturas/presupuestos.ts, webapp/src/worker/lecturas/cuotas.ts, webapp/src/worker/groups.ts, webapp/src/client/app/Presupuestos.tsx, webapp/src/client/app/PresupuestoDetalle.tsx, webapp/src/client/app/Cuotas.tsx, webapp/src/client/app/pagos.css, webapp/src/client/app/panel/Tarjetas.tsx, webapp/src/client/i18n/areas/presupuestos.ts, webapp/test/presupuestos-detalle.test.ts, webapp/test/cuotas.test.ts, webapp/test/pagos-calendario.test.ts, tickets/backlog/2026-12-17-web-app-pulido-presupuestos-cuotas-y-pagos.md, tickets/done/2026-12-17-web-app-pulido-presupuestos-cuotas-y-pagos.md
cierre: cierra-sola
esfuerzo: high
```

### 5. `web-app-pulido-estadisticas-comparacion`

**Yala web: comparar con el mes o el año, y un flujo que sigue tus filtros** · 2 h

En la app eliges comparar con el mes o con el año; en la web, no. Con «Ver solo», la misma pantalla enseña dos gastos distintos. El mismo neto se llama de tres maneras.

**Alcance**

- Selector «Mes / Año» en Resumen, Distribución y Tendencias.
- Flujo con «Ver solo»: atenuar lo no elegido y decir por qué el total difiere (devoluciones y lo planificado).
- Curva por día en rangos de hasta 92 días; «Por cuenta» en la divisa de cada cuenta.
- Hoja de filtros en la Comparativa (el servidor ya los acepta).
- Un solo nombre para el neto y «A este ritmo cierras el mes en…» en gastos hormiga.
- Período y pestaña de Estadísticas en la dirección.

**Cómo se sabe que está bien**

- Diciembre entero como rango da 31 puntos.
- Con «Ver solo Hogar», el flujo lo deja claro.
- Un enlace copiado abre la misma pestaña y período.

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** Los dos primeros y web-app-pulido-preferencias-completas.

```yaml
toca: webapp/src/client/app/Estadisticas.tsx, webapp/src/client/app/estadisticas/Tendencias.tsx, webapp/src/client/app/estadisticas/Distribucion.tsx, webapp/src/client/app/estadisticas/Sankey.tsx, webapp/src/client/app/Reportes.tsx, webapp/src/client/app/navegacion.ts, webapp/src/worker/lecturas/estadisticas.ts, webapp/src/worker/lecturas/tendencias.ts, webapp/src/worker/lecturas/hormiga.ts, webapp/src/client/i18n/areas/estadisticas.ts, webapp/src/client/i18n/areas/tendencias.ts, webapp/test/estadisticas-categorias.test.ts, webapp/test/tendencias.test.ts, tickets/backlog/2026-12-17-web-app-pulido-estadisticas-comparacion.md, tickets/done/2026-12-17-web-app-pulido-estadisticas-comparacion.md
cierre: cierra-sola
esfuerzo: high
```

### 6. `web-app-pulido-grupos-y-personas`

**Yala web: abrir un gasto desde una persona y buscar por importe** · 1,5 h

Desde Personas no puedes ver cómo se repartió un gasto. Buscar «120» no encuentra el gasto de 120. «Saldar» aparece con quien ya dejó el grupo y falla.

**Alcance**

- En Personas, la fila abre el mismo detalle con reparto que en el grupo.
- Buscar en un grupo por importe y también entre los pagos, como `BuscarEnGrupoLogic`.
- Sin «Saldar» si la otra persona ya no está activa.
- La cifra de una persona suma lo que te debe por ventas en cuotas, como `VentasEnFicha`.
- CSV del más antiguo al más reciente. En un grupo archivado, la nota dice que primero hay que desarchivarlo.

**Cómo se sabe que está bien**

- «120» encuentra el gasto y el pago de 120.
- La cifra de Diego es la de su ficha en la app.
- El CSV empieza por el gasto más antiguo.

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** web-app-pulido-presupuestos-cuotas-y-pagos (comparten `groups.ts`).

```yaml
toca: webapp/src/client/app/Grupos.tsx, webapp/src/client/app/Personas.tsx, webapp/src/client/app/GastoGrupo.tsx, webapp/src/client/app/api.ts, webapp/src/worker/groups.ts, webapp/src/worker/lecturas/personas.ts, webapp/src/worker/lecturas/grupoEstadisticas.ts, webapp/src/client/i18n/areas/personas.ts, webapp/src/client/i18n/areas/grupos.ts, webapp/test/personas.test.ts, webapp/test/grupos-detalle.test.ts, webapp/test/grupo-estadisticas.test.ts, tickets/backlog/2026-12-17-web-app-pulido-grupos-y-personas.md, tickets/done/2026-12-17-web-app-pulido-grupos-y-personas.md
cierre: cierra-sola
esfuerzo: high
```

### 7. `web-app-pulido-textos-y-remates`

**Yala web: textos parejos en los idiomas y remates de Registros** · 1,5 h

En Argentina quedan «usa tu iPhone» y «todavía tienes». Un registro abierto sigue con el importe viejo hasta recargar.

**Alcance**

- es-AR: «usá», «Hacelo», «tenés» y «acá» en Estadísticas, Cuentas, Divisas, Presupuestos y Bandeja.
- pt-PT y francés: el mismo trato en todas las pantallas (Pagos, Presupuestos, Registros, resumen de grupo).
- Inglés: «Panel», «Distribution» y «Settle», como la app. Quitar `est.nota` y `soloGrupos`, que ya no son verdad.
- Detalle del registro: se vuelve a pedir al refrescar y, si falla, lo dice con «Reintentar».
- ⌘K abre el presupuesto elegido. Reportes cabe a 390 px.

**Cómo se sabe que está bien**

- Ningún imperativo en «tú» en es-AR; una prueba lo vigila.
- Cambiar un importe y volver a la pestaña actualiza el detalle.

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** Los anteriores (toca textos de casi todas las áreas).
- **Ojo:** `i18n/areas/registros.ts` y `grupo-estadisticas.ts` (una línea de francés y una de pt-PT) no caben en los 15: van en el lote de Grupos o en el siguiente.

```yaml
toca: webapp/src/client/i18n/en.ts, webapp/src/client/i18n/es-AR.ts, webapp/src/client/i18n/areas/estadisticas.ts, webapp/src/client/i18n/areas/cuentas.ts, webapp/src/client/i18n/areas/divisas.ts, webapp/src/client/i18n/areas/presupuestos.ts, webapp/src/client/i18n/areas/bandeja.ts, webapp/src/client/i18n/areas/pagos.ts, webapp/src/client/i18n/areas/registros-detalle.ts, webapp/src/client/app/Registros.tsx, webapp/src/client/app/Busqueda.tsx, webapp/src/client/app/reportes.css, webapp/test/idiomas.test.ts, tickets/backlog/2026-12-17-web-app-pulido-textos-y-remates.md, tickets/done/2026-12-17-web-app-pulido-textos-y-remates.md
cierre: cierra-sola
esfuerzo: high
```

### 8. `web-app-pulido-peso-de-la-pagina`

**Yala web: que entre rápido** · 1,5 h

La página que se descarga al entrar pasó de 54 KB a 275 KB comprimidos: cinco veces más. Más de la mitad son los textos de los 16 idiomas, y cada persona usa uno.

**Alcance**

- Cargar solo los textos de área del idioma de la persona, como ya hace `i18n.ts` con los generales.
- Partir por sección lo que no hace falta al entrar (Estadísticas, Reportes, Cuotas, Metas).
- Subir `vite` y `vitest` dentro de su versión mayor: `npm audit` marca fallos críticos en herramientas de desarrollo. En lo que se publica no hay ninguno.

**Cómo se sabe que está bien**

- Lo que se descarga al entrar baja de 130 KB comprimidos.
- `idiomas.test.ts` sigue comprobando los 16.
- `npm audit` sin críticos.

- **Despliegue:** Sí, del Worker (Dan). **SQL:** No.
- **Depende de:** Va al final: toca la carga de todas las pantallas.
- **Ojo:** Separar los textos por idioma puede pedir tocar los 23 archivos de `i18n/areas/`. Si la carga no se puede resolver en el empaquetado, hay que autorizar esa carpeta entera.

```yaml
toca: webapp/vite.config.ts, webapp/vitest.config.ts, webapp/package.json, webapp/package-lock.json, webapp/src/client/i18n.ts, webapp/src/client/main.tsx, webapp/src/client/i18n/areas/comun.ts, webapp/src/client/app/Shell.tsx, webapp/test/idiomas.test.ts, tickets/backlog/2026-12-17-web-app-pulido-peso-de-la-pagina.md, tickets/done/2026-12-17-web-app-pulido-peso-de-la-pagina.md
cierre: cierra-sola
esfuerzo: high
```

## Fuera de estos lotes

- **YAL-527, cifras con metas y préstamos.** Va en `shared-core/`. Conviene antes de producción, aunque la web publicada ya tiene esa diferencia.
- **YAL-557, pasar dinero a tu cuenta de ahorros no llena la meta.** Parece un fallo de la app que la web copia. Leído en iOS, reproducido en la web. Primero iOS.
- **Volver a aplicar `qa/cloud/metas_2_4_tables.sql` después de `web4_01` aborta**: exige cuatro políticas en `savings_goals` y habría cinco. No daña datos. Para Dan.
- **Límite «según lo que ganas»:** necesita la detección de ingresos fijos del Flujo de caja. Mientras, solo el aviso.
- **Comparativa contra el período anterior:** la web corta en el día de hoy y la app, en el último día con registros. La web coincide con Estadísticas. Decidir si se iguala.

## Orden propuesto para publicar

1. Dan despliega `2.4` a staging y aplica ahí `web4_01`.
2. Entran los lotes de pulido 1 y 2. Dan los despliega a staging y aplica `web5_01` corregido.
3. Jürgen la mira en staging con su cuenta de prueba. Con su visto bueno, producción.
4. Los otros seis lotes entran después, sin prisa.

## Cómo se midió

- **GitHub:** los 23 PR, uno por uno, y los PR abiertos contra `2.4`.
- **En marcha:** la web compilada y su Worker de verdad, sobre una nube falsa con datos inventados (8 cuentas, 8 meses de registros, dos divisas, cuotas, préstamo, venta, metas y 4 grupos). 26 direcciones en claro y oscuro a tres anchos, 13 idiomas más a 390 px, y seis cuentas distintas: normal, vacía, «solo Grupos», sin permisos de SQL, con la nube caída y con preferencias cambiadas.
- **Contra iOS:** leyendo el código de `Yala/` en `2.4`. La app no se compiló ni se ejecutó. Las capturas de la app son las de la auditoría del 16-dic y llevan otros datos.
- **Staging y producción:** solo se miró qué página sirven.
- **Sin probar:** cuentas reales, entrar con Apple, Google o QR, Safari, el SQL en un Postgres, abrir el Excel en la app, y el teclado de un teléfono de verdad. Las tres escrituras de Grupos no se enviaron.
