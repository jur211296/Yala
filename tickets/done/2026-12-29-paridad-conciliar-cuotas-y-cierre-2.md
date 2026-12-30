---
id: 2026-12-29-paridad-conciliar-cuotas-y-cierre-2
status: done
priority: medium
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Conciliador.tsx
  - webapp/src/client/app/conciliadorMotor.ts
  - webapp/src/client/i18n/areas/conciliador.ts
  - webapp/src/worker/conciliador.ts
  - webapp/supabase/web6_01_escritura_personal.sql
---
# Paridad app y web: Conciliar: cuotas y cierre (2 de 2)

**Qué gana la persona.** Reconoce una compra en cuotas, deja editar antes de registrar y ajusta el saldo al final.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-conciliar-cuotas-y-cierre-2`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### No se puede mandar lo que falta a la Bandeja (CTA-06, media)

- **En el iPhone:** Botón «A la Bandeja», que guarda lo marcado para revisarlo después.
- **En la web:** Solo «Registrar» o «Atrás».
- **Arreglo:** Añadir «A la Bandeja» con origen «Estado de cuenta».
- **Código iPhone:** `Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift:584`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:558`

### No se puede mover a otra cuenta un registro que no está en el banco (CTA-07, media)

- **En el iPhone:** Cada registro ofrece moverlo a otra cuenta o «Dejarlo aquí».
- **En la web:** La lista es solo de lectura.
- **Arreglo:** Añadir «Moverlo a…» con las cuentas de la misma moneda.
- **Código iPhone:** `Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift:466`, `Yala/App/Logic/Conciliador/ConciliadorModelo.swift:720`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:506`

### Si no cuadra al terminar, la web no ofrece ajustar el saldo (CTA-08, media)

- **En el iPhone:** Con una diferencia al final ofrece «Ajustar S/ …» y crea el ajuste el último día del período.
- **En la web:** Dice «Quedó a S/ … del banco» y solo deja cerrar.
- **Ejemplo, y prueba de cierre:** Banco S/ 945 y Yala S/ 950: la app ofrece ajustar −S/ 5.00; la web, nada.
- **Arreglo:** Añadir «Ajustar» al cierre, también por moneda.
- **Código iPhone:** `Yala/App/Views/Accounts/Conciliador/ConciliadorListoView.swift:103`, `Yala/App/Logic/Conciliador/ConciliadorModelo.swift:881`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:575`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Terminado el 2026-12-30 (YAL-868). Pruebas en `webapp/test/paridad3-conciliar/aplicar.test.ts` y `sql/`.

- **CTA-06** «A la Bandeja» guarda lo marcado para revisarlo después, con origen «Estado de cuenta» y sin exigir categoría.
- **CTA-07** Cada registro que solo está en Yala se puede mover a otra cuenta de su moneda o dejar donde está. Las transferencias, los ajustes y los gastos de grupo no se mueven.
- **CTA-08** Si al terminar no cuadra, ofrece «Ajustar» la diferencia, moneda por moneda, con fecha del último día del período: banco S/ 945 y Yala S/ 950 ofrece ajustar S/ -5.00.
- Falta para que funcione: aplicar `webapp/supabase/web9_21_paridad_conciliar.sql` en staging y producción antes de desplegar la web. Sin él, «A la Bandeja» no sale y lo demás funciona.
