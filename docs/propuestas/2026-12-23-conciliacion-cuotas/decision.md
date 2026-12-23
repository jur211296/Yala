# Decisión: compras en cuotas en la conciliación

Jürgen, 23-dic-2026, sobre la [maqueta](https://claude.ai/artifact/LWYT8TnnimrTZDe5CA1z8d). Copia local: `index.html`
(se genera con `fuente/build.py`).

- **B · Su propia tarjeta**: una sección con una tarjeta por compra, con el avance, la cuota del mes y su interés.
- **«Compra completa» viene elegida** y marcada, como todo lo que falta.
- **Con cuotas anteriores registradas como gastos sueltos viene «Solo esta cuota»**, con el aviso. Igual si la compra es de
  antes de que la tarjeta estuviera en Yala: su saldo inicial ya puede incluirla.
- **Si ya la tiene como un solo gasto, se pasa ESE gasto a cuotas** (pregunta de Jürgen sobre la maqueta). Viene elegido si el
  banco dice el total y coincide; si solo escribe «CUOTA 02/06», Yala pregunta y no viene nada elegido.

Descartadas: A (en su día) y C (fila y detalle).

## Lo que cambió al construirlo

- El panel de abajo es sólido, con esquinas redondeadas (Jürgen, sobre las capturas).
- La pregunta de la dudosa dice «¿Es la compra de esta cuota? El monto encaja, pero no estamos seguros»: también sale cuando el
  banco dice el total y el nombre no se parece.
- Un aviso más, «Ya tienes en Yala un registro parecido», y el de «antes de la tarjeta» cubre también el último ajuste de saldo.
