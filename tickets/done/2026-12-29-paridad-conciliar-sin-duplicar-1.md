---
id: 2026-12-29-paridad-conciliar-sin-duplicar-1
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
---
# Paridad app y web: Conciliar no duplica gastos (1 de 2)

**Qué gana la persona.** El gasto del viernes que el banco cobra el lunes coincide, y el monto propuesto es el del banco.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-conciliar-sin-duplicar-1`: ahí está cada diferencia con su captura.

**Antes de empezar, Jürgen decide:**

- En la conciliación, ¿qué monto viene elegido cuando no coinciden? Recomendación: el del banco en los dos: estás conciliando para cuadrar con él.

## Arreglos

### El mismo gasto del viernes y del lunes sale como que falta y se registra dos veces (CTA-01, alta)

- **En el iPhone:** Un gasto que el banco asienta 3 a 5 días después, con un fin de semana en medio, coincide solo. Si solo se parece, Yala pregunta «¿Son el mismo gasto?» y no lo cuenta como faltante.
- **En la web:** Solo empareja de 2 días antes a 1 después. Ese gasto sale marcado en «Faltan en Yala» y también en «Solo en Yala». Con «Registrar» queda duplicado.
- **Ejemplo, y prueba de cierre:** Wong S/ 50: en Yala el viernes 6 de noviembre, en el banco el lunes 9; saldo de partida S/ 1,000. App: coincide y el saldo queda en S/ 950. Web: 1 falta (marcada) y 1 solo en Yala; al registrar, S/ 900 frente a S/ 950 del banco. Ejecutado con el motor de la web.
- **Arreglo:** Llevar a la web la regla del fin de semana y la pregunta «¿Son el mismo gasto?», con «Sí, es el mismo», «No, agregar aparte» y deshacer.
- **Nota:** En la app los pares de la primera pasada salen sin IA; la IA añade más (permiso aparte).
- **Código iPhone:** `Yala/App/Logic/Conciliador/ConciliadorMotor.swift:51`, `Yala/App/Logic/Conciliador/ConciliadorMotor.swift:443`, `Yala/App/Logic/Conciliador/ConciliadorMotor.swift:544`
- **Código Web:** `webapp/src/client/app/conciliadorMotor.ts:40`, `webapp/src/client/app/conciliadorMotor.ts:163`

### La app corrige el monto al del banco por defecto y la web deja el tuyo (CTA-02, alta)

- **En el iPhone:** Cada «Monto distinto» llega con «Usar el del banco» elegido.
- **En la web:** Cada «Monto distinto» llega con «Dejar el mío» elegido.
- **Ejemplo, y prueba de cierre:** Wong: S/ 50 en Yala, S/ 55 en el banco, saldo de partida S/ 1,000. Si solo aceptas lo propuesto: app S/ 945, que cuadra; web S/ 950, a S/ 5 del banco. Ejecutado con el motor de la web.
- **Arreglo:** Empezar en la web con todos los montos distintos en «Usar el del banco», o decidir uno de los dos y ponerlo en ambos.
- **Nota:** El comentario de la web dice que copia a la app; la app hoy hace lo contrario.
- **Código iPhone:** `Yala/App/Logic/Conciliador/ConciliadorModelo.swift:294`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:143`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-29, YAL-822)

- **CTA-01.** El gasto del viernes que el banco cobra el lunes coincide solo (Wong: S/ 950). Lo que se parece se pregunta, con «Sí, es el mismo», «No, agregar aparte» y deshacer; también lo de los últimos 5 días del período anterior. Sin la segunda pasada con IA, que en la app lleva su propio permiso.
- **CTA-02.** Decidido el 29-dic: viene elegido el monto del banco (Wong: S/ 945, cuadra). A una transferencia o un gasto de grupo la web no le cambia el monto y lo explica.
- **Pruebas.** `webapp/test/paridad-importar-conciliar/conciliar.test.ts` y `YalaTests/ParidadImportarConciliar/ParidadConciliarTests.swift`, con los ejemplos de este ticket.
- **Despliegue.** Dan aplica `webapp/supabase/web9_03_paridad_importar_conciliar.sql`. La web sale con la 2.4.
