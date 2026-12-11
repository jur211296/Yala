# Tanda de QA de Jürgen · 2.4, barrido parte A (11-dic-2026)

<!-- guion-check:inicio -->
> ✅ **Nada fuera:** los 28 de `tickets/qa/` y las cards «in qa» del tablero salen en el guion · comprobado el 2026-12-11 con `qa/scripts/guion-tanda-check.py`.
<!-- guion-check:fin -->

## Resumen

- **Revisadas:** 39 cards «in qa» y 15 tickets de `tickets/qa/`.
- **Cerradas:** 27 cards.
- **Probado en el simulador:** el recorrido de la app entera, idiomas y tamaños, y 7 clases de interfaz de 2.4 (19 casos, todos en verde).
- **Para el iPhone de Jürgen ahora: nada.** Ninguna card pasa el filtro doble: grave y además imposible de validar en el
  simulador o con pruebas. Lo de dos teléfonos espera los despliegues de Dan. Lo de TestFlight espera la build 2.4.
- **Preguntas de visto bueno:** ninguna nueva.
- **Tiempo:** ~1 h 30 min de sesión; ~49 min de pruebas de interfaz.

## Bloqueantes

Ninguno.

## Para después de los despliegues de Dan: dos teléfonos (Yala Dev contra staging)

Montaje: el iPhone 14 con Yala Dev de `2.4` y un segundo teléfono o simulador, cada uno con una cuenta de staging, y
los dos en un mismo grupo de prueba. Antes de empezar, comprueba que staging anuncia `manifestVersion 17` y
`groupsManifestVersion 5`:
`curl -s -A yala https://yala-gateway-staging.misty-surf-6866.workers.dev/config`. Unos 10 minutos. No bloquea la
subida.

1. En el teléfono A: Compartido → Personas → la otra persona → «Le presté» S/ 100 con fecha de devolución.
   - Esperado: en B sale «Me prestó» S/ 100 con su fecha, no un pago normal.
2. En B, abona S/ 40.
   - Esperado: en A, el préstamo queda en S/ 60 con la barra de lo devuelto.
3. En A, crea la meta `PRUEBA-Meta` atada a una cuenta, y en B abre Planificación → Metas.
   - Esperado: la meta llega a B con el mismo avance.
4. En A, pasa un gasto con tarjeta a cuotas (`PRUEBA-Televisor`, 6 cuotas), y en B abre Planificación → Cuotas.
   - Esperado: «Cuota 1 de 6» en los dos.
5. Borra todo lo `PRUEBA-…` en A.
   - Esperado: en B no queda nada.

## Lo que pasó a done

| Card | Motivo | Evidencia |
|---|---|---|
| `…bandeja-yl22` Notificaciones dentro de la Bandeja | Prueba del flujo completo | Avisos24UITests (PR #1407); Bandeja en el recorrido |
| `…nombr-s9eo` Ajustes › Cuentas | Simulador y prueba | Recorrido (Ajustes › Cuentas) y Cuentas24UITests |
| `…viv-d97y` Formulario de cuenta | Prueba del flujo | Cuentas24UITests y capturas del PR #1427 |
| `…rbgh` Panel: «Tu gasto del mes» | Prueba del flujo | GastoDelMesCalculoTests y Cuentas24UITests |
| `…36m1` Bienvenida: importar el último estado de cuenta | Prueba del flujo | Importar24UITests (6) |
| `…3ejh` Aprobar pago desde el aviso | Prueba del flujo; Face ID no es grave | Avisos24AprobarUITests (6) y unitarias; humo tras la subida |
| `…zvtu` Asistente de favorito: pasar a transferencia | Probado hoy | LoteAsistentes24AsistenteUITests 2/2 |
| `…ztn0` Asistentes: «Atrás» desde el resumen | Probado hoy | LoteAsistentes24AsistenteUITests 2/2 |
| `…zqzy` SE con letra grande en Nuevo registro | Tamaños, criterio de Jürgen | LoteAsistentes24NuevoRegistroSEUITests; SE XXL en el recorrido |
| `…9ffx` Ícono de los favoritos de transferencia | Visual pequeño con prueba | Prueba del PR #1378 |
| `…t1ck` Menú rápido más grande | Probado hoy | MenuRapidoArrastrarUITests 2/2 |
| `…pwce` Cerrar sesión sin iCloud que confirme | Probado hoy | SignOutProgressScreenUITests en verde (120 s) |
| `…shgd` Conciliador | Prueba del flujo; no pide iPhone | ConciliadorUITests (8, PR #1422) |
| `…m77n` Integraciones parte 1 | Prueba del flujo | Integraciones24 (11) |
| `…8ksw` Integraciones parte 2 | Prueba del flujo; tamaños | IntegracionesGuia24 (3) |
| `…kags` Guías ya vistas no se repiten | No es grave | Pruebas del PR #1404 |
| `…i939` Live Activity del pago planificado | Prueba del flujo | LiveActivities24UITests y capturas del PR #1409 |
| `…857b` Live Activity de la voz | Prueba del flujo | LiveActivities24UITests |
| `…d1nd` Live Activity del umbral de presupuesto | Prueba del flujo | LiveActivities24 y paridad en unitarias |
| `…26cw` Guardar el gasto de Apple Pay desde la tarjeta | Prueba del flujo | LiveActivities24UITests (Guardar y Deshacer) |
| `…fcaz` Live Activity tras Apple Pay | No es grave (si no abre, queda la notificación) | Prueba de interfaz; humo tras la subida |
| `…r66k` Live Activities: las cuatro tarjetas | Construidas y probadas | LiveActivities24UITests |
| `…c5dg` Predicción del mes | Simulador | Recorrido: cifras que cuadran, SE XXL sin cortes |
| `…7jy1` Cuotas | Probado hoy | Cuotas24UITests 4/4 |
| `…rhvi` Metas | Probado hoy | Metas24UITests 2/2 |
| `…d8xd` Notificaciones 2.4 (parte 1) | Prueba del flujo | Avisos24UITests; el push nocturno de Grupos espera a Dan |
| `…8hkj` Tutoriales y guías | Prueba del flujo | Tutoriales24 (13) |

## Lo que se queda

| Card o ticket | Qué es | Qué lo retiene |
|---|---|---|
| `tablero-el-recordatorio-de-deuda-dice-lleva-sema-lzss` | Recordatorio de deuda con fecha | Espera despliegue de Dan (`g43_01`, grupos v5) |
| `tablero-redisenar-las-notificaciones-desde-cero-b4jc` | Rediseñar las notificaciones | Su parte 3 espera el mismo despliegue |
| `tablero-integraciones-2-4-parte-3-leer-recibos-d-eqnq` | Recibos por correo | Espera el despliegue del gateway y la prueba con recibos reales |
| `tablero-lote-p12-presupuestos-y-avisos-con-ia-a1vw` | Lote P12 de presupuestos con IA | La IA espera `budgets.suggest` y el servidor v15 |
| `tablero-notificaciones-inteligentes-con-ia-rfmz` | Notificaciones inteligentes con IA | Espera `budgets.suggest` |
| `tablero-presupuestos-recomendados-con-ia-utmy` | Presupuestos recomendados con IA | Espera `budgets.suggest` |
| `tablero-guardar-primeros-pasos-completado-en-la-vb5f` | Primeros pasos guardado en la cuenta | Decisión de Jürgen: hacer o no la capa S1 |
| `tablero-endurecer-el-conector-mcp-en-produccion-pv2l` | Endurecer el conector MCP | Despliegue de Dan a producción; no es prueba de la app |
| `tablero-los-goldens-del-gateway-hacen-en-serie-l-j93f` | Goldens del gateway | Credenciales de staging que el barrido no tiene |
| `tablero-mezcla-con-voz-de-los-reels-ig-semana-3-vfsf` | Reels de marketing | Territorio de Lola; los escucha Jürgen |
| `tablero-no-se-guarda-cuantos-tokens-gasta-cada-f-3z6j` | Coste por función de IA | Lectura de telemetría de producción; no es prueba de la app |
| `tablero-yala-web-probar-a-entrar-en-produccion-c-yzxs` | Yala web: entrar con Google y con el iPhone | Cuentas de Jürgen en producción |
| `tablero-ventas-en-cuotas-lo-que-te-pagan-en-cuot-nbvk` | Ventas en cuotas | Parte B de este barrido |
| `2026-12-10-cuotas-2-4-device-qa` | Cuotas en el iPhone (ticket) | Su card pasó a done con Cuotas24UITests 4/4; mover el ticket queda fuera del `toca:` de esta sesión |
| `groups-settlement-reminder-stale-clock` | Reloj del recordatorio de deuda (ticket) | Espera despliegue de Dan (`g43_01`) |
| `2026-11-21-ia-ampliada-produccion-navegadores-publicada` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `2026-11-22-cuenta-limite-tarjeta-campo-sincronizado` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `2026-12-02-fluidez-panel-y-scroll` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `2026-12-03-legal-y-privacidad-2-3-1` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `2026-12-03-solo-gastos-lote-d-fuera-de-pantalla` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `2026-12-04-tirones-registros-y-panel-2-3-1` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `cloud-activation-time-is-unmeasured-between-the-claim-and-the-cutover` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `insights-small-recurring-spending-card` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `new-record-suggests-previous-descriptions` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `onboarding-sigue-los-estilos-del-resto-de-la-app` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `own-telemetry-panel-by-sections` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `scheduled-payments-show-subscription-logos` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
| `siri-free-users-on-device-model-awaits-decision` | Ticket de 2.3 o 2.3.1 | No es de 2.4: fuera del alcance de la parte A; sigue como lo dejó el barrido final de 2.3.1 |
