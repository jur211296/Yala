---
id: maquetas-rediseno-app-web
status: done
priority: high
area: web
created: 2026-12-28
updated: 2026-12-28
source: Pedido de Jürgen del 28-dic-2026 («siento que hay demasiadas cosas que parecen IA»). Card YAL-800. Diseño en docs/propuestas/2026-12-28-rediseno-app-web/ y https://claude.ai/artifact/NQkzwy9gJbEscVetXug9Tx
---
# App web: propuesta de rediseño con la identidad de 2.4 y la mascota

**Estado: diseño cerrado. Jürgen aprobó la versión 2 el 28-dic-2026** («Apruebo la versión 2, cierra la maqueta y encola las piezas de implementación», t2594s14043). No se tocó `webapp/`. Las piezas de abajo las encola Frank; cada una abre su ticket.

**Decidido por Jürgen (28-dic-2026):** Panel en dos columnas · la Gota en la barra lateral · oscuro azul noche · cuentas en la barra lateral. Las otras opciones salieron de la maqueta. Pidió rehacer Reportes: «La vista de reportes es demasiado pobre».

## Lo medido en la web de hoy (28-dic-2026, `84a4a2443`, 1440 px, cuenta de muestra)

- Degradados decorativos: tarjetas de cuenta (`app.css`, dos capas), íconos de Yala IA (`chat-ia.css` ×2, `insights-ia.css`) y el velo del fondo claro (`--bg-velo`).
- Panel: la columna izquierda termina en 1.099 px y la derecha en 3.280; el 84 % de la izquierda queda vacío. Once tarjetas apiladas a la derecha.
- Presupuestos: cinco rellenos del mismo índigo a la vista (menú, pestaña y tres botones).
- 25 tamaños de letra y 22 radios distintos en px. En Chrome las cifras caen en Nunito: `ui-rounded` solo existe en Safari.
- El fondo claro es `#FAFBFF`; la app usa `#F4F4F6` desde el 19-nov-2026 (`YalaTheme.light`).
- La mascota no aparece en ninguna pantalla.

## Reglas del diseño propuesto

- Fondo plano de la app y tarjetas blancas con borde fino. Sin degradados en la interfaz (el del cuerpo de la Gota es de su dibujo).
- El índigo relleno es solo para la acción. Lo elegido va en blanco sólido (pestañas) o en tinte suave (menú, filas).
- Seis tamaños de letra: 13, 15, 17, 22, 28 y 44. Letra del sistema e Inter donde no hay SF. Moneda y decimales chicos.
- Un presupuesto pasado va en ámbar, nunca en rojo.
- La Gota sale de `MascotaDibujo.swift` y `MascotaPose.swift`. Una sola se mueve por pantalla, hasta 64 px en uso, nunca encima de un monto.
- Anchos: hasta 760 px, celular; hasta 1.120, barra de íconos; más, barra completa con las cuentas.

## Estadísticas y Reportes (versión 2)

- **Reportes › Comparativa:** cuatro cifras con su cambio y seis meses, «Qué movió tu gasto» (barras a los dos lados del cero), lo que más cambió y la tabla que se abre por categoría, necesidad o cuenta. Contra el mes anterior o el mismo mes del año pasado, siempre al mismo día.
- **Reportes › Flujo de caja (nueva en la web):** saldo al cierre de cada mes con lo real y lo estimado, el mes elegido paso a paso, real contra estimado por categoría y la tabla mes a mes.
- **Estadísticas:** Resumen (para decidir hoy, salud, gastos hormiga), Tendencias (saldo, entradas o salidas contra el mes anterior, calendario de gasto, día de la semana, necesidades por mes) y Distribución (recorrido del dinero, agrupar por categoría, subcategoría, comercio o cuenta, etiquetas).
- Turquesa: entra o mejora. Índigo: sale. Ámbar: un gasto que subió o se pasó. Siempre con flecha o signo, nunca solo color.

## Plan de implementación: 14 piezas

Una sesión de unas 2 h y 15 archivos como máximo por pieza. Rutas desde `webapp/src/client/`, salvo las que empiezan por `worker/` (`webapp/src/worker/`) o `test/` (`webapp/test/`). Los archivos citados existen en `2.4` al 28-dic-2026, menos los marcados como nuevos.

**Orden.** Tanda 1: la 1, sola. Tanda 2: la 2 y después la 3, porque la barra lateral lleva la Gota. Tanda 3: de la 4 a la 13. Tanda 4: la 14, sola.

**No van a la vez:** 3 y 6 (`Shell.tsx`) · 11 y 12 (`Reportes.tsx`) · 2 y 13 (`Configurar.tsx`) · 4 y 10 (`SaludFinanciera.tsx`, si el Panel cambia su tarjeta).

| # | Pieza | Espera a | Archivos |
|---|---|---|---|
| 1 | **Base.** Tokens de la app en claro y azul noche, seis tamaños de letra, un juego de botones y la cifra. Fuera los degradados y Nunito; Inter servida desde aquí para quien no tiene SF | nada | `styles.css`, `app.css`, `tema.ts`, `fonts/`, `app/Monto.tsx`, `app/Cifra.tsx`, `app/preferencias.ts`, `test/base-visual.test.ts` |
| 2 | **La Gota.** El dibujo con sus estados y gestos, «La Gota te dice», el vacío y el interruptor en Ajustes | 1 | Nuevos: `app/mascota/Gota.tsx`, `GotaDice.tsx`, `Vacio.tsx`, `mascota.css`, `i18n/areas/mascota.ts` y su prueba. `app/Configurar.tsx` |
| 3 | **Marco y navegación.** Barra lateral con Registrar, cuentas y Yala IA; íconos en ancho medio; barra y «+» del celular | 2 | `app/Shell.tsx`, `app/icons.tsx`, `app.css`, `app/navegacion.ts`, `i18n/areas/navegacion.ts`, `test/navegacion.test.ts` |
| 4 | **Panel.** Dos columnas, gráfica contra el mes anterior. Respeta «Configurar Panel»: cada sección dice si va en la columna ancha o en la angosta, y el orden elegido manda dentro de cada una | 3 | `app/Panel.tsx`, `app/panel/Tarjetas.tsx`, `InsightsIA.tsx`, `panel.css`, `insights-ia.css`, `i18n/areas/panel.ts`, `test/panel-tarjetas.test.ts` |
| 5 | **Registros.** Un día por tarjeta, columnas, filtros en una línea y detalle al costado | 3 | `app/Registros.tsx`, `FilaRegistro.tsx`, `RegistrosFiltros.tsx`, `RegistrosCalendario.tsx`, `registros-filtros.css`, `calendario.css` |
| 6 | **Bandeja.** De panel lateral a pantalla propia, con la categoría sugerida y «Guardar los completos» | 3 | `app/Bandeja.tsx`, `BandejaDetalle.tsx`, `bandeja.css`, `Shell.tsx`, `i18n/areas/bandeja.ts`, `test/bandeja.test.ts` |
| 7 | **Presupuestos y Pagos.** Lista con lo que te queda, detalle al costado, ámbar en vez de rojo y calendario compacto | 3 | `app/Presupuestos.tsx`, `PresupuestoDetalle.tsx`, `presupuestos.css`, `Pagos.tsx`, `PagoDetalle.tsx`, `PagosCalendario.tsx`, `pagos.css` |
| 8 | **Cuotas y Metas.** Una barra por cuota, lo que pagas y lo que te pagan, y metas con su ritmo | 3 | `app/Cuotas.tsx`, `cuotas.css`, `Metas.tsx`, `metas.css`, `i18n/areas/cuotas.ts`, `i18n/areas/metas.ts` |
| 9 | **Grupos y Personas.** Quién debe a quién, saldos con la Gota y cuentas claras | 3 | `app/Grupos.tsx`, `GrupoResumen.tsx`, `GastoGrupo.tsx`, `GrupoGestion.tsx`, `GrupoEstadisticas.tsx`, `Personas.tsx`, `grupos-detalle.css`, `personas.css` |
| 10 | **Estadísticas.** Resumen para decidir, Tendencias con calendario de gasto y Distribución con el recorrido del dinero | 3 | `app/Estadisticas.tsx`, `app/estadisticas/` (`Tendencias`, `Distribucion`, `Grafica`, `Sankey`, `DetalleCategoria` y sus tres CSS), `SaludFinanciera.tsx`, `salud-financiera.css` |
| 11 | **Reportes: Comparativa.** Cifras con su cambio, qué movió tu gasto y la tabla que se abre, con seis meses por fila | 3 | `app/Reportes.tsx`, `reportes.css`, `worker/lecturas/comparativa.ts`, `i18n/areas/reportes.ts`, `test/comparativa.test.ts` |
| 12 | **Reportes: Flujo de caja, solo consulta** | 11 | Nuevos: `app/FlujoDeCaja.tsx`, `flujo.css`, `worker/lecturas/flujo.ts`, `i18n/areas/flujo.ts`, `test/flujo.test.ts`. `app/Reportes.tsx`, `app/navegacion.ts` |
| 13 | **Yala IA, entrada, Cuentas y Ajustes** | 3 | `app/ChatIA.tsx`, `chat-ia.css`, `App.tsx`, `QrLogin.tsx`, `app/Cuentas.tsx`, `CuentaDetalle.tsx`, `cuentas.css`, `Configurar.tsx`, `ajustes/ajustes.css` |
| 14 | **Hojas y repaso final.** Nuevo registro, búsqueda e importar; después ancho medio, oscuro, contraste y textos largos en los 16 idiomas | 4 a 13 | `app/Apuntar.tsx`, `apuntar/apuntar.css`, `formulario.css`, `Hoja.tsx`, `Busqueda.tsx`, `Importar.tsx`, `importar.css` |

**Lo que vale para todas**

- La referencia es la maqueta: `docs/propuestas/2026-12-28-rediseno-app-web/` (`yala.css` y `reportes.css` traen los valores; `gota.js`, el dibujo). Son datos de muestra y no llevan cifras que copiar.
- No cambian las cuentas del servidor ni lo que hace cada acción, salvo lo que diga su pieza.
- Capturas de antes y después en claro y oscuro a 1440, 900 y 390 px. El arnés local, sin staging: `~/Claude/entregas/Yala--maquetas-rediseno-app-web/arnes/` en la Max.
- `test/base-visual.test.ts` cuida los tokens: la pieza 1 lo actualiza y las demás no agregan colores sueltos.

**La pieza 12 tiene un riesgo propio.** El plan ya se guarda en la nube (`cashflow_plans`, `cashflow_lines`, `cashflow_overrides`), pero la web no lo lee: falta la lectura y comprobar que su permiso alcance. La proyección tiene que dar lo mismo que la del iPhone; empieza por esa prueba.

**Sin decidir, va con lo de hoy:** el tema «Liquid Glass» de la web lleva un degradado de fondo. Es un extra que la persona elige; la pieza 1 no lo quita sin preguntarle a Jürgen.
