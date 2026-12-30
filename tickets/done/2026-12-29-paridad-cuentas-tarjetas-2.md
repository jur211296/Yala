---
id: 2026-12-29-paridad-cuentas-tarjetas-2
status: done
priority: medium
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Conciliador.tsx
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/app/Cuentas.tsx
  - webapp/src/client/i18n/areas/cuentas.ts
  - webapp/src/worker/lecturas/cuentas.ts
---
# Paridad app y web: Tarjetas: varias monedas, corte y diseño (2 de 2)

**Qué gana la persona.** Añades otra moneda a una tarjeta, pones su corte y ves su diseño.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuentas-tarjetas-2`: ahí está cada diferencia con su captura.

## Arreglos

### No se ve ni se edita el diseño de tus tarjetas en la web (CTA-35, media)

- **En el iPhone:** Plantilla, color, patrón, ícono, chip y últimos 4 dígitos, en el Panel y al abrir la cuenta.
- **En la web:** Un círculo con el ícono y el color.
- **Arreglo:** Leer el diseño guardado, pintarlo en la web y después permitir editarlo.
- **Nota:** El diseño ya viaja en las preferencias de la cuenta; la web no lo lee.
- **Código iPhone:** `Yala/App/Views/Panel/DisenoTarjeta/CardDesignEditorView.swift:82`, `Yala/App/Views/Panel/Sheets/HojaCuentaTarjeta/HojaCuentaTarjetaCara.swift:16`, `Yala/App/Views/Panel/DisenoTarjeta/CardDesignEditorView.swift`, `Yala/App/Views/Panel/AccountCardView.swift`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:55`, `webapp/src/client/app/Cuentas.tsx:174`

### Una tarjeta con saldo a favor sale como deuda negativa (CTA-13, baja)

- **En el iPhone:** Si no debes nada dice «Tu saldo terminaría en» con el monto en positivo.
- **En la web:** Dice siempre «Tu deuda terminaría en» y cambia el signo.
- **Ejemplo, y prueba de cierre:** Tarjeta con S/ 120 a favor. App: Tu saldo terminaría en S/ 120.00. Web: Tu deuda terminaría en −S/ 120.00.
- **Arreglo:** Decir «deuda» solo si el saldo es negativo.
- **Nota:** En «Listo» pasa algo parecido: la web dice siempre «Saldo en Yala» y la app, «Tu deuda en Yala».
- **Código iPhone:** `Yala/App/Views/Accounts/Conciliador/ConciliadorResultadoView.swift:558`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:637`

### Sin día de corte, la web no lleva a ponerlo (CTA-43, baja)

- **En el iPhone:** Botón «Añadir fechas», que abre Editar.
- **En la web:** Texto «Hazlo al editar la cuenta», sin botón.
- **Arreglo:** Poner el botón «Añadir fechas».
- **Código iPhone:** `Yala/App/Views/Panel/Sheets/AccountDetailSheet.swift:302`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:200`

### El formulario no explica el ciclo ni cuándo llegará el aviso (CTA-44, baja)

- **En el iPhone:** Dice «Lo que gastes hasta el 10 lo pagas el 25 del mismo mes» y «Te avisamos el…». Sin día de corte no ofrece días antes.
- **En la web:** No lo explica. Deja elegir «5 días antes» aunque no haya día de corte.
- **Ejemplo, y prueba de cierre:** Tarjeta sin corte y aviso 5 días antes: la web lo guarda; en la app el aviso sale el mismo día del pago.
- **Arreglo:** Añadir las dos explicaciones y ocultar los días antes sin día de corte.
- **Código iPhone:** `Yala/App/Views/Accounts/AccountFormView.swift:1477`, `Yala/App/Views/Accounts/AccountFormView.swift:1494`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:750`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-869)

- **CTA-35.** La cuenta se abre con su tarjeta: plantilla, color, patrón, ícono, chip y últimos 4, con los mismos colores que en el iPhone (los mismos casos corren en las dos pruebas). «Diseñar tarjeta» la cambia. En la lista y en la tira del Panel se ve el diseño que la persona eligió; sin elegir ninguno, esas dos siguen como estaban.
- **CTA-13.** Con saldo a favor, el conciliador dice «Tu saldo terminaría en S/ 120.00». La frase «Tu deuda en Yala» de «Listo» la trae el PR 1803.
- **CTA-43.** Sin día de corte sale «Añadir fechas», que abre Editar.
- **CTA-44.** El formulario explica el ciclo y dice qué día llega el aviso. Sin día de corte no ofrece días antes, y el servidor guarda «el mismo día».

Necesita `webapp/supabase/web9_24_paridad_cuentas_orden_diseno.sql`. Sin ella, la web lee el orden, las cuentas elegidas y los diseños del iPhone, y al cambiarlos dice que todavía no está disponible.

Pruebas: `webapp/test/paridad3-cuentas/`. Capturas: `capturas/2026-12-30-paridad3-cuentas/`. Se ve cuando Dan despliegue la web.
