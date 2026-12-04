# Barrido final de la 2.3 antes de la build 16 — 1-dic-2026

Mini, sesión nocturna (22:30–23:40 de Lima). iPhone 14 de pruebas (iOS 27.2.1) por Device MCP con **Yala Dev compilada
de `origin/2.3` (`fcf1b79457`) más el PR del lote de cuatro bugs, todavía en cola** (https://github.com/jur211296/Yala/pull/1278),
contra staging. El arreglo de «Entre todos» de Dividir una boleta (PR 1272) ya estaba en 2.3.

**Qué entró desde la build 15.** El lote de cuatro bugs del barrido anterior: Temas en blanco, propina pedida en Dividir
una boleta, Google y «Solo crear mi cuenta» perdidos al reabrir en la puerta de Grupos, y «entre todos» en un gasto de
grupo desde un recibo. Lo demás mergeado desde la build 15 no toca la app (CI, notas de TestFlight y memoria).

## Los cuatro arreglos

| Arreglo | Cómo se probó | Resultado |
|---|---|---|
| 1 · Temas en blanco | iPhone 14: aparato en claro, app en Liquid Glass (y desde Oscuro) › Temas › «Sistema»; luego el aparato a oscuro con la hoja abierta | **Pasa**: texto oscuro y legible sin cerrar la hoja, y la hoja sigue al sistema · `capturas/antes-1-*` y `despues-1-*` |
| 2 · Propina pedida en Dividir una boleta | iPhone 14: boleta real de S/ 175 con Yo, Nero y Ana, «suma 10 % de propina» | **Pasa**: S/ 192.50 sin aviso de total; Yo 64.19 / Nero 64.17 / Ana 64.14; «Te deben S/ 128.31»; «Registrar mi parte» deja la parte en la Bandeja · `capturas/antes-2-*` y `despues-2-*` |
| 3 · Google perdido al reabrir en la puerta de Grupos | iPhone 14: Yala Dev reinstalada › «Dividir gastos con amigos» › Entrar con Google › «Solo crear mi cuenta» › «Vuelve a abrir Yala» › reabrir | **Pasa**: tras el consentimiento, Google se lanza solo, sin los dos botones · `19-*.png`. El camino destapó H3 |
| 4 · «Entre todos» en un gasto de grupo desde un recibo | Tests: `EntreTodosEsTodoElGrupoTests` (8 casos, mutante muerto) en el PR 1278 | **Cerrado por tests**: un grupo de 3 necesita tres cuentas y el asistente solo invita por enlace; el reparto es lógica pura |

## Regresión de los flujos críticos

| Flujo | Dónde | Resultado |
|---|---|---|
| Google por la puerta principal: cerrar sesión › Entrar con Google › «Cargar mis datos y entrar» | iPhone 14, staging | Pasa: vuelven Efectivo S/ 145, el pago planificado y los grupos |
| Google por la puerta de Grupos, usuario nuevo: «Solo crear mi cuenta» | iPhone 14, staging | Pasa: nombre y Grupos vacío · `17-*.png` |
| Activar Yala completo desde solo Grupos (cuenta de la nube) | iPhone 14, staging | Pasa: alta de tres preguntas y Panel con Primeros pasos · `18-*.png` |
| Dividir una boleta con foto y texto | iPhone 14, staging | Pasa con la frase con coma; sin coma, H1 |
| Dividir una boleta con voz | iPhone 14 | **No con voz real**: el iPhone no oye el altavoz del Mac (`say` a volumen 100 dio «No te escuché»). El dictado no cambió desde el 29-nov y Jürgen lo validó el 30-nov; se probó la frase escrita |
| Crear grupo (asistente de 6 pasos) | iPhone 14 | Pasa · `11-*.png` |
| Registrar un gasto (Nuevo registro) | iPhone 14 | Pasa tras crear la primera cuenta · `12-*.png` |
| Gasto de grupo | iPhone 14 | Sin cuentas no se guarda (H2); con una cuenta pasa y se refleja en ella · `13-*.png` |
| Pagos planificados (asistente de 9 pasos) | iPhone 14 | Pasa: «Luz», S/ 80 aprox., día 20 · `14-*.png` |
| Yala IA | iPhone 14, staging | Pasa con «Simular Pro»: «¿Cuánto gasté este mes en restaurantes?» → S/ 55 (25 personal + 30 del grupo) · `15-*.png`. Sin Pro, el muro sin precios es lo esperado en Yala Dev instalada a mano |
| Ajustes y Temas en claro y en oscuro | iPhone 14 | Pasa · `10-*.png`, `16-*.png` |

Evidencia completa: `~/Claude/entregas/2026-12-01-barrido-final-qa-2-3-antes-build-16/evidencia/`.
Tiempo en el iPhone 14: ~60 min. Pruebas de interfaz (XCUITest): ninguna; el presupuesto no se usó.

## Hallazgos

| # | Qué | Prioridad | Card |
|---|---|---|---|
| H2 | **Sin ninguna cuenta, un gasto de grupo tampoco se guarda.** En Yala completo sin cuentas, la hoja Cuenta de «Nuevo gasto» dice «Aún no tienes cuentas» sin botón, y salir pide descartar. Misma raíz que H6 del barrido anterior (Nuevo registro), ahora también en Grupos y en quien activa desde solo Grupos. La salida es Panel › «Crea tu primera cuenta», que es el primer paso de Primeros pasos. | media, 2.4 (se suma a la card de H6) | `tablero-nuevo-registro-sin-cuentas-la-hoja-cuent-x40x` |
| H3 | **Instalación nueva por «Dividir gastos con amigos»: un minuto de espera y «se perderán 82 cambios»** que la persona no hizo. Con «Esperar» sigue a «Ya casi está · Sesión cerrada · Vuelve a abrir Yala» y todo termina bien. No rompe el flujo. | media, 2.4 | `tablero-instalacion-nueva-por-dividir-gastos-con-78iw` |
| H1 | Dividir una boleta: con «Nero pagó el ceviche y la chicha entre todos», sin coma, el ceviche queda «Entre todos» (3 de 3). Con coma, bien. Se corrige con un toque en la revisión. | baja, 2.4 | `tablero-dividir-una-boleta-con-nero-pago-el-cevi-fyvn` |

Ningún hallazgo rompe un flujo sin salida, así que ninguno pidió PR de arreglo en esta sesión.
