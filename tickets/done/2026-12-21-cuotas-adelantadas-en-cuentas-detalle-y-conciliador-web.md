---
id: 2026-12-21-cuotas-adelantadas-en-cuentas-detalle-y-conciliador-web
status: done
priority: medium
area: webapp
created: 2026-12-21
updated: 2026-12-21
card: YAL-615
source: encargo 2026-12-21-tanda-web-cuotas-adelantadas (sigue a YAL-598, iPhone, y YAL-606, pantalla Cuotas de la web).
---

# Web: Cuentas, el detalle del registro y el conciliador cuentan las cuotas adelantadas

## Qué cambia para quien usa Yala web

- **Cuentas › tarjeta:** lo que adelantaste pasa de «En cuotas» a «Pagas en el corte». Lo que debes no cambia.
- **Detalle del registro:** una compra con todo lo que faltaba adelantado dice «Pagada», no «Cuota 2 de 6».
- **Conciliador:** la compra llega con sus cuotas adelantadas. Si el banco cobra una sin número y ya no tocaba ninguna, se
  reconoce como cuota de esa compra, sin número y sin contarla como que falta. Es lo que hace el iPhone.

## Qué se tocó

- `lecturas/cuentas.ts`, `lecturas/registros.ts` y `conciliador.ts` piden `installment_prepaid_count` y lo pasan a `terminos()`.
- `conAdelantadas` (`lecturas/registros.ts`) relee sin la columna solo si la nube no la tiene (42703) o no la deja leer
  (42501). Con otro fallo no relee: enseñaría como no adelantado lo que sí se adelantó.

## Lo que queda fuera

- `lecturas/cuotas.ts` y `escrituraCuotas.ts` releen ante cualquier fallo. En «Adelantar cuotas» eso puede guardar un total
  menor que el real si la primera lectura se corta: card aparte.
- Desplegar: va con el Worker de la web.
