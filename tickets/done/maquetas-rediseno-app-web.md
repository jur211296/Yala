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

**Estado: versión 2, espera el visto bueno de Jürgen a Estadísticas y Reportes.** No se tocó `webapp/`. Este ticket cierra el diseño; cada pieza de abajo abre el suyo.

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

El voto de esta versión queda en la base del artifact, `votos/jurgen-v2`.

## Piezas (máximo ~15 archivos y ~2 h cada una)

La 1 primero; después la 2 y la 3; de la 4 a la 13 pueden ir en paralelo; la 14 cierra. La 3 y la 6 comparten `Shell.tsx`, y la 11 y la 12, `Reportes.tsx`: no van a la vez.

1. **Base:** tokens, letra, botones y cifra. `styles.css`, `app.css`, `tema.ts`, `Monto.tsx`, `Cifra.tsx`, `preferencias.ts`, `fonts/`, `base-visual.test.ts`.
2. **La Gota:** `mascota/Gota.tsx`, `GotaDice.tsx`, `Vacio.tsx`, `mascota.css` (nuevos), textos en 16 idiomas e interruptor en `Configurar.tsx`.
3. **Marco y navegación:** `Shell.tsx`, `icons.tsx`, `app.css`, `navegacion.ts`, `i18n/areas/navegacion.ts`, `navegacion.test.ts`.
4. **Panel:** `Panel.tsx`, `panel/Tarjetas.tsx`, `panel/InsightsIA.tsx`, `panel.css`, `insights-ia.css`, `i18n/areas/panel.ts`, `panel-tarjetas.test.ts`. Respeta «Configurar Panel».
5. **Registros:** `Registros.tsx`, `FilaRegistro.tsx`, `RegistrosFiltros.tsx`, `RegistrosCalendario.tsx`, `registros-filtros.css`, `calendario.css`.
6. **Bandeja a pantalla propia:** `Bandeja.tsx`, `BandejaDetalle.tsx`, `bandeja.css`, `Shell.tsx`, `i18n/areas/bandeja.ts`, `bandeja.test.ts`.
7. **Presupuestos y Pagos:** `Presupuestos.tsx`, `PresupuestoDetalle.tsx`, `presupuestos.css`, `Pagos.tsx`, `PagoDetalle.tsx`, `PagosCalendario.tsx`, `pagos.css`.
8. **Cuotas y Metas:** `Cuotas.tsx`, `cuotas.css`, `Metas.tsx`, `metas.css` y sus textos.
9. **Grupos y Personas:** `Grupos.tsx`, `GrupoResumen.tsx`, `GastoGrupo.tsx`, `GrupoGestion.tsx`, `GrupoEstadisticas.tsx`, `Personas.tsx`, `grupos-detalle.css`, `personas.css`.
10. **Estadísticas:** `Estadisticas.tsx`, `estadisticas/`, `estadisticas.css`, `tendencias.css`, `sankey.css`, `SaludFinanciera.tsx`, `salud-financiera.css`.
11. **Reportes: Comparativa:** `Reportes.tsx`, `reportes.css`, `worker/lecturas/comparativa.ts` (seis meses por fila), `i18n/areas/reportes.ts`, `comparativa.test.ts`.
12. **Reportes: Flujo de caja:** `FlujoDeCaja.tsx`, `flujo.css`, `worker/lecturas/flujo.ts`, `i18n/areas/flujo.ts`, `flujo.test.ts` (nuevos), `Reportes.tsx`, `navegacion.ts`. El plan ya está en la nube (`cashflow_plans`, `cashflow_lines`, `cashflow_overrides`), pero la web no lo lee: falta la lectura y comprobar su permiso. La proyección tiene que dar lo mismo que la del iPhone. Primero solo consulta.
13. **Yala IA, entrada, Cuentas y Ajustes:** `ChatIA.tsx`, `chat-ia.css`, `App.tsx`, `QrLogin.tsx`, `Cuentas.tsx`, `CuentaDetalle.tsx`, `cuentas.css`, `Configurar.tsx`, `ajustes.css`.
14. **Hojas y repaso final:** `Apuntar.tsx`, `apuntar.css`, `formulario.css`, `Hoja.tsx`, `Busqueda.tsx`, `Importar.tsx`, `importar.css`; ancho medio, oscuro, contraste y textos largos en los 16 idiomas.
