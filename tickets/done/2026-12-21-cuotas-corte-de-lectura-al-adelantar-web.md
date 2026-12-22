---
id: 2026-12-21-cuotas-corte-de-lectura-al-adelantar-web
status: done
priority: medium
area: webapp
created: 2026-12-21
updated: 2026-12-21
card: YAL-675
source: revisor de 2026-12-21-cuotas-adelantadas-en-cuentas-detalle-y-conciliador-web (YAL-615).
---

# Web: un corte de lectura no hace olvidar las cuotas ya adelantadas

## Qué cambia para quien usa Yala web

- **Adelantar, editar o quitar cuotas:** si la lectura de la compra se corta, la web dice que no pudo y no guarda nada.
  Antes seguía como si no hubiera cuotas adelantadas: con 3 adelantadas, adelantar 1 más guardaba 1 en vez de 4.
- **Pantalla Cuotas:** si esa lectura se corta, las compras salen como no disponibles, no como sin adelanto.

## Qué se tocó

- `escrituraCuotas.ts` (`compraEditable`) y `lecturas/cuotas.ts` (`filasDeCompras`) leen con `conAdelantadas`: releen sin
  `installment_prepaid_count` solo si la nube no tiene la columna (42703) o no la deja leer (42501).
- Pruebas: `webapp/test/cuotas-adelanto-fallo-lectura/`. Con el código anterior caen 12 de las 17.

## Lo que queda fuera

- Desplegar: va con el Worker de la web.
