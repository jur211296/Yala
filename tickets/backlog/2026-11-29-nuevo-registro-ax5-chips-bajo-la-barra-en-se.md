---
id: 2026-11-29-nuevo-registro-ax5-chips-bajo-la-barra-en-se
status: backlog
priority: medium
area: "accesibilidad, nuevo registro"
created: 2026-11-29
updated: 2026-11-29
---
# A AX5 en el iPhone SE, los chips de Nuevo registro quedan bajo la barra de «Guardar»

Visto al cerrar el arreglo de la cuenta larga (29-nov-2026, simulador iPhone SE 3.ª gen., iOS 27.2, seed `una-cuenta`). Con
el texto más grande (AX5) y el teclado cerrado, la barra de abajo («Para guardar, falta el monto y la categoría» y
«Guardar») ocupa casi media pantalla y la fila de chips (Hoy · Cuenta · #) queda debajo, difuminada. Dos arrastres hacia
arriba en XCUITest (sobre el scroll y sobre la pregunta del monto) no la subieron. Capturas en
`~/Claude/entregas/2026-11-29-arreglos-avisos-vaciar-correo-y-cuenta-larga/evidencia/despues-2-nuevo-registro-ax5.png`.

Sin medir: si un dedo humano sí la desplaza (el gesto sintético puede no llegar al scroll del formulario). Primer paso:
probarlo a mano en el simulador o en el iPhone. Lo que toca está en `NewTransactionView.swift` (`SaveAreaPlacement`).
