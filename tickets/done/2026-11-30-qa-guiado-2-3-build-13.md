---
id: 2026-11-30-qa-guiado-2-3-build-13
status: done
priority: high
area: "qa"
created: 2026-11-30
updated: 2026-11-30
source: "pedido de Jürgen del 30-nov-2026 16:30 Lima: QA de la 2.3 build 13, solo lo que falta probar"
qa-status: passed
qa-date: 2026-11-30
qa-notes: 9 de 10 pasaron en el iPhone 14 con la build 13; Dividir una boleta fallo con dos cards de 2.3
---
# QA guiado de la 2.3 build 13

Sesión con Jürgen en el iPhone 14 de QA, con Yala 2.3 (13) de TestFlight. El detalle, prueba por prueba, está en
`docs/qa/qa-guiado-2-3-build-13/guion.md`.

## Resultado

- **Pasaron (9):** el correo del banco con push y la app cerrada, el borrador con categoría y cuenta sin Pro, un gasto
  un aviso, los avisos que se limpian solos, entrar con Apple a la cuenta de Google, la web con Apple y Conecta tu IA.
  Las de Pro con Sandbox y Volver a tu iCloud las dio por buenas Jürgen.
- **Falló (1):** el dictado de «Dividir una boleta» reparte mal dos cosas, con cards de 2.3.
- **Cards nuevas:** 5 de 2.3 (botón sin grupos, propina a partes iguales, Primeros pasos que reaparece, nombre dictado,
  teclado) y 5 de 2.4 (texto de cortesía, recibo de ejemplo, aviso de presupuesto sin permiso, «Volver a Pro», ofertas).
- **Tablero:** 51 cards de 2.3 pasaron de «in qa» a done, 13 por la sesión y 38 por la revisión de lo que el guion no traía.
