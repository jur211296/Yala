---
id: 2027-01-01-monto-tapado-con-texto-al-maximo
status: backlog
priority: low
area: "records, a11y"
created: 2027-01-01
updated: 2027-01-01
source: Visto al probar YAL-940; la versión anterior (`5a9b7da28`) hace lo mismo.
---
# Con el texto al máximo, el teclado deja tapado el monto de Nuevo registro

Con el tamaño de texto de accesibilidad más grande (AX5) en un iPhone 17 Pro, al escribir el monto la barra de encima del
teclado (Hoy · Cuenta · # y «Guardar») ocupa media pantalla y el número queda detrás. La fila «+ −» de YAL-940 la hace unos
40 pt más alta, pero enseña el resultado de la cuenta.

Probado y sin efecto: `ScrollViewReader.scrollTo` a la fila del monto al subir el teclado, con ancla abajo y arriba.

## Hecho cuando

En AX5 se ve el monto que se está escribiendo, en un iPhone 17 Pro y en un iPhone SE.
