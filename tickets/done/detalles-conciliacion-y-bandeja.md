---
id: detalles-conciliacion-y-bandeja
status: done
priority: medium
area: "conciliador, inbox, yala-web, importar24, periods"
created: 2026-12-24
updated: 2026-12-24
card: YAL-747
source: "encargo 2026-12-24-detalles-conciliacion-y-bandeja; hallazgos del barrido final de 2.4"
---

# Detalles de la conciliación y la Bandeja

## Qué cambia para quien usa la app

- **Cuotas desde Yala web.** Una compra que la conciliación mandó a la Bandeja en cuotas entra con sus cuotas al aprobarla en la web, y
  su fila dice «12 cuotas» en la web y en el iPhone. Lo de la web funciona cuando se despliegue Yala web.
- **Conciliación.** «1 coincide», en singular. Sin nada marcado, el botón dice «Registrar», apagado y sin número. En una tarjeta, las
  fechas del ciclo salen enteras en la cabecera y la barra dice «Ciclo». Con letra grande, el aviso de categorías sube a la cabecera y
  el panel de abajo deja sitio a la lista.
- **«Empieza con tu último mes».** El paso de las páginas, ya hecho, dice «Leí 2 de 3 páginas» y no «Leyendo 3 páginas».
- **Portugués.** La mascota de un grupo dice «Despesas anotadas», como el resto de la app.
- **El último segundo del día.** Lo apuntado entre las 23:59:59 y la medianoche ya cuenta en su día, su mes y su año.

## Lo que hay que saber

- La fecha se ajusta al guardar (`FechaDeRegistro`); los períodos no se tocan. Lo ya guardado en ese segundo no se repara.
- La lectura de un PDF contra el servidor desplegado se comprueba con `LecturaRealDeUnPDFTests`, a mano: gasta IA y pide un secreto.
