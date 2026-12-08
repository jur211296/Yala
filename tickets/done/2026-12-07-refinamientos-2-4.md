---
id: 2026-12-07-refinamientos-2-4
status: done
priority: medium
area: "panel, boton-mas"
created: 2026-12-07
updated: 2026-12-08
card: tablero-refinamientos-2-4-menu-rapido-mas-grande-t1ck
source: "pedido de Jürgen del 7-dic-2026 (21:47 Lima), lote de refinamientos 2.4"
---

# Refinamientos 2.4: el menú rápido del «+» más grande y fácil de tocar

## 1. Abanico del «+»: círculos más grandes y separados

Pedido: «siento las bolas muy pequeñas, quiero que ocupen más espacio, más grandes, más diámetro… Así pequeños y tan
cerca, tu dedo puede taparlos».

Antes: círculos de 48 pt a 104 pt del «+», con unos 6 pt entre uno y otro. Después: círculos de 64 pt (Apple pide 44)
a 168 pt del «+», con unos 23 pt entre uno y otro. El arco se encoge solo si el sitio no da (un iPhone chico girado),
sin bajar de 140 pt. El nombre de la opción resaltada sale encima del círculo sin empujarlo y, en la mitad derecha del
arco, alineado a su borde derecho para no salirse con letra grande. El «+», la hoja del toque corto y Reducir
movimiento no cambian.

Pruebas: `YalaTests/Refinamientos24/MenuRapidoMasGrandeTests` (tamaño, hueco, cabe en SE, girado e iPad, soltar elige;
mutante 48 pt / 104 pt → 4 rojos) y `YalaUITests/Refinamientos24/MenuRapidoArrastrarUITests` (mantener, arrastrar y
soltar abre Nuevo registro; soltar junto al «+» no abre nada).

Capturas: `capturas/2026-12-07-refinamientos-2-4/` (antes y después en el iPhone 17 Pro, después en el SE y en el SE con
letra de accesibilidad máxima).

Sin probar en pantalla: horizontal e iPad (Device MCP reflejaba el iPhone de Jürgen y no se le quitó); lo cubre la
prueba unitaria con los tamaños de esos contenedores.
