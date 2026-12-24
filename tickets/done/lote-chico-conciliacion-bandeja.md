---
id: lote-chico-conciliacion-bandeja
status: done
priority: medium
area: "conciliador, inbox, importar"
created: 2026-12-23
updated: 2026-12-23
card: YAL-732
source: "hallazgos de los cierres del 22 y 23-dic; Jürgen autorizó encolar el lote el 23-dic"
---

# Lote chico de conciliación y Bandeja

## Qué cambia para quien usa la app

1. **«Apunta desde tu IA» nombra a Claude, ChatGPT o Grok** en los 16 idiomas.
2. **«Revisa los signos» al conciliar una tarjeta.** Si casi todo lo leído entró como ingreso, el resultado lo avisa antes de
   guardar y dice qué hacer: mandarlo a la Bandeja y cambiarlo a gasto ahí. Yala no cambia ningún signo.
3. **Las transferencias sin nombre salen como «Transferencia»**, no con la línea del nombre en blanco.
4. **«Empieza con tu último mes» distingue una página que tardó demasiado** de una que no se lee bien, también cuando
   ninguna llegó a tiempo.
5. **La Bandeja vacía se lee entera en un iPhone SE con la letra más grande** del ajuste normal, con la mascota y sin ella.
   Si la escena de la Gota no cabe, la Gota lo dice en su globo; y si ni eso cabe, se desplaza. Antes el mensaje acababa en
   «…» o el título de la Bandeja subía hasta la X.
6. **El «lo hizo» de la Gota se ve al terminar de conciliar**: 0,8 s antes del resultado. Con «Reducir movimiento», sin
   demora.

## Lo que hay que saber

- **Cuándo avisa.** Solo en cuentas de tarjeta de crédito, con 5 movimientos o más y más del 80 % en positivo, en el total o
  en una sola página: el error es de página, y en un estado de cuenta de tres el total no llegaría al umbral
  (`ConciliadorSignosTarjeta`). Sale también en «no hay registros de ese mes», desde donde se guarda sin ver la lista.
- **Qué cuenta como transferencia.** La lectura no trae un campo que lo diga. Se toma por transferencia lo que lo dice en el
  medio de pago o en el tipo y, dentro de una lista, lo que llega sin comercio, sin nota y sin tipo de comercio: es lo que se
  le pide al modelo para una persona o una transferencia. Un recibo suelto sin nombre legible sigue vacío. La categoría se
  busca con la nota leída, no con este nombre.
- **`ConciliadorModelo.swift` se tocó en dos líneas** (estaba fuera del encargo): no pisar con vacío el nombre que puso la
  fábrica, y esperar el gesto final. El emparejado no cambia.
- **La Bandeja con texto de accesibilidad (AX1 a AX5) ya se desplazaba entera** antes de este lote: medido en iPhone 17 Pro y
  capturado. El corte real era el del SE sin accesibilidad.
- Capturas de antes y después: `capturas/2026-12-23-lote-chico-conciliacion-bandeja/`.
