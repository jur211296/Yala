---
name: nube-falsa-no-prueba-el-contrato-sql
description: En la web, una prueba con la nube falsa no dice si la función SQL acepta la llamada; el caso exacto que manda el Worker va también en correr.sh contra Postgres
metadata:
  type: feedback
  indice: medir-y-entregar
  titulo: La nube falsa no prueba el contrato SQL
---

El 30-dic-2026 (YAL-851), al reusar `web_discard_linked_draft`, vi que el Worker de YAL-850 la llamaba con `p_payment: null`. La base lo
rechaza con el pago vivo; su prueba salía verde porque la nube falsa contesta «hecho» a cualquier función.

**Why:** el error se ignoraba en el código («si falla, sigue ahí»), así que ni la prueba ni un log lo enseñaban.

**How to apply:** por cada función SQL que llame un código nuevo, un caso en `sql/casos.sql` con los mismos argumentos que manda el Worker,
también si la función ya existía. Y la nube falsa repite las negativas de la base (como `mover` en
`webapp/test/paridad2-pagos-metas/nube.ts`), no solo el camino bueno.
