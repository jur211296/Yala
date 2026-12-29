---
id: 2026-12-29-paridad-conciliar-sin-duplicar-2
status: done
priority: high
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Conciliador.tsx
  - webapp/src/client/app/conciliadorMotor.ts
  - webapp/src/client/i18n/areas/conciliador.ts
  - webapp/src/worker/conciliador.ts
---
# Paridad app y web: Conciliar no duplica gastos (2 de 2)

**Qué gana la persona.** El gasto del viernes que el banco cobra el lunes coincide, y el monto propuesto es el del banco.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-conciliar-sin-duplicar-2`: ahí está cada diferencia con su captura.

## Arreglos

### Lo que registras desde la web entra sin categoría (CTA-04, alta)

- **En el iPhone:** Propone una categoría para cada movimiento y no deja registrar mientras falte alguna.
- **En la web:** No propone ni deja elegir categoría: todo entra sin ella y hay que ponerla después en Registros.
- **Ejemplo, y prueba de cierre:** 20 movimientos que faltan: en la app entran clasificados; en la web, los 20 salen en «Sin categoría» en Estadísticas.
- **Arreglo:** Añadir a cada fila la categoría, con una sugerencia por comercios ya registrados y el selector de siempre.
- **Código iPhone:** `Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift:608`, `Yala/App/Views/Accounts/Conciliador/ConciliadorEditarFilaSheet.swift:105`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:551`, `webapp/src/client/i18n/areas/conciliador.ts:84`

### La web no recuerda el nombre que usa el banco (CTA-14, baja)

- **En el iPhone:** Aprende cómo escribe el banco ese comercio para la próxima vez, y lo dice.
- **En la web:** No lo aprende; el aviso no lo menciona.
- **Arreglo:** Guardar el nombre del banco al confirmar las parejas con otro nombre.
- **Código iPhone:** `Yala/App/Logic/Conciliador/ConciliadorModelo.swift:921`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:545`

### La web no avisa si una tarjeta viene con los signos al revés (CTA-15, baja)

- **En el iPhone:** Avisa cuando los consumos de la tarjeta parecen haber entrado como ingresos.
- **En la web:** No avisa.
- **Arreglo:** Añadir el mismo aviso.
- **Código iPhone:** `Yala/App/Views/Accounts/Conciliador/ConciliadorAvisoSignos.swift:37`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:408`

### Lo que falta no sale agrupado por día, ni se marcan todas las monedas a la vez (CTA-16, baja)

- **En el iPhone:** Lista por día con el total de cada uno; «Marcar todos» vale para todas las monedas.
- **En la web:** Lista seguida con la fecha en cada fila; «Marcar todos» vale solo para la moneda abierta.
- **Arreglo:** Agrupar por día con su total y marcar todas las monedas.
- **Código iPhone:** `Yala/App/Logic/Conciliador/ConciliadorLogica.swift:171`, `Yala/App/Logic/Conciliador/ConciliadorModelo.swift:742`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:431`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-822)

- **CTA-04.** Cada movimiento que falta lleva su categoría, sugerida por los comercios ya registrados, con el selector de siempre. Sin categoría no se registra, como en la app.
- **CTA-14.** La web recuerda cómo escribe el banco cada comercio y lo dice. Necesita web9_03; sin ella concilia igual y no lo promete.
- **CTA-15.** Avisa cuando los consumos de una tarjeta parecen haber entrado como ingresos.
- **CTA-16.** Lo que falta sale por día con su total, y «Marcar todos» vale para todas las monedas.
- **Pruebas.** `webapp/test/paridad-importar-conciliar/conciliar.test.ts` y `YalaTests/ParidadImportarConciliar/ParidadConciliarTests.swift`, con los ejemplos de este ticket.
- **Despliegue.** Dan aplica `webapp/supabase/web9_03_paridad_importar_conciliar.sql`. La web sale con la 2.4.
