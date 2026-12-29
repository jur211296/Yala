---
id: 2026-12-29-paridad-nuevo-registro-moneda-y-cuenta
status: done
priority: high
area: "web, records"
created: 2026-12-29
updated: 2026-12-29
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Apuntar.tsx
  - webapp/src/client/app/api.ts
  - webapp/src/client/app/apuntar/CapturaIA.tsx
  - webapp/src/client/app/apuntar/SelectorCategoria.tsx
  - webapp/src/client/app/apuntar/sugerencias.ts
  - webapp/src/client/i18n/es.ts
  - webapp/src/worker/escrituraMovimientos.ts
---
# Paridad app y web: Nuevo registro: la moneda y la cuenta correctas

**Qué gana la persona.** Elegir dólares usa tu cuenta en dólares, un gasto pide su categoría y ves el tipo de cambio.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-nuevo-registro-moneda-y-cuenta`: ahí está cada diferencia con su captura.

## Arreglos

### Elegir otra moneda cambia de cuenta en la app, pero en la web se queda en la misma cuenta (NUEVO-01, alta)

- **En el iPhone:** El menú de moneda ofrece solo las monedas de tus cuentas y, al elegir una, cambia a la cuenta que la tiene.
- **En la web:** El menú ofrece 54 monedas y elegir una no cambia la cuenta: el gasto queda en esa cuenta con otra moneda.
- **Ejemplo, y prueba de cierre:** Con «BCP Soles» elegida y otra cuenta en dólares, escribes 50 y eliges dólares. App: bajan 50 USD de la cuenta en dólares. Web: el registro de 50 USD queda en «BCP Soles», cuyo saldo baja el equivalente en soles, y la cuenta en dólares no cambia.
- **Arreglo:** En la web, al elegir una moneda, pasar a la cuenta que la tiene y ofrecer primero las de tus cuentas; decidir si se conservan las demás para gastos en el extranjero.
- **Nota:** La app sí conserva una moneda distinta de la cuenta cuando la trae un favorito o un registro anterior (NewTransactionViewModel:335).
- **Código iPhone:** `Yala/App/ViewModels/NewTransactionViewModel.swift:164-177`, `Yala/App/Views/Transactions/NewTransactionView.swift:1441-1449`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:568-583`, `webapp/src/worker/escrituraMovimientos.ts:385-402`, `webapp/src/worker/lecturas/cuentas.ts:355-358`

### La web deja guardar un gasto sin categoría (NUEVO-02, alta)

- **En el iPhone:** «Guardar» sigue apagado hasta elegir categoría y avisa «Para guardar, falta la categoría».
- **En la web:** Basta con monto y cuenta. El registro se guarda sin categoría.
- **Ejemplo, y prueba de cierre:** Monto 30, cuenta Efectivo, sin categoría: la app no deja guardar; la web guarda y esos S/ 30 quedan sin categoría en Estadísticas y no entran en un presupuesto por categoría.
- **Arreglo:** Pedir la categoría en la web al guardar un gasto o un ingreso, también en «Registrar ahora» y en la captura con IA.
- **Nota:** Mismo comportamiento en la captura con IA (CapturaIA:329-347) y en «Registrar ahora» de Favoritos.
- **Código iPhone:** `Yala/App/ViewModels/NewTransactionViewModel.swift:543-584`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:360-409`, `webapp/src/worker/escrituraMovimientos.ts:385-391`, `webapp/src/client/app/api.ts:169-174`

### La web no muestra ni deja cambiar el tipo de cambio de un gasto en otra moneda (NUEVO-10, media)

- **En el iPhone:** Ves «≈ S/…» bajo el monto y «Tipo de cambio de hoy», que puedes corregir.
- **En la web:** No aparece ninguna conversión; se guarda con la tasa del día.
- **Ejemplo, y prueba de cierre:** 100 USD pagados a 3.80 por el banco y la tasa del día es 3.70: en la app corriges a S/ 380; en la web queda en S/ 370.
- **Arreglo:** Mostrar la conversión en la hoja web y permitir editar la tasa; el servidor debe aceptarla.
- **Nota:** Las tasas del caso son un ejemplo.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1453-1477`, `Yala/App/ViewModels/NewTransactionViewModel.swift:1112-1131`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:560-607`, `webapp/src/worker/escrituraMovimientos.ts:307-311`

### En una transferencia entre monedas, la web no enseña cuánto llegará (NUEVO-11, media)

- **En el iPhone:** Muestra la tasa y el monto que llega ya calculado; puedes editar cualquiera de los dos.
- **En la web:** Un campo «Llegan» vacío: «Si lo dejas vacío, se convierte con la tasa del día.» No ves la cifra antes de guardar.
- **Ejemplo, y prueba de cierre:** De soles a dólares, S/ 380: la app enseña los dólares que entrarán; la web no dice nada hasta después de guardar.
- **Arreglo:** Pedir la tasa al elegir las cuentas y rellenar «Llegan» con el valor calculado, editable.
- **Código iPhone:** `Yala/App/Views/Transactions/NewTransactionView.swift:1915-1917`, `Yala/App/ViewModels/NewTransactionViewModel.swift:881-926`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:609-624`, `webapp/src/worker/escrituraMovimientos.ts:351`, `webapp/src/client/i18n/areas/apuntar.ts:32-33`

### La cuenta que sale puesta no es la misma (NUEVO-12, media)

- **En el iPhone:** La del filtro del Panel, o la última que usaste. En una transferencia con dos cuentas, el destino ya va puesto.
- **En la web:** Siempre la primera cuenta de tu lista, y el destino vacío.
- **Ejemplo, y prueba de cierre:** Tu primera cuenta es Efectivo y sueles pagar con BCP: la app abre con BCP; la web, con Efectivo, y si no lo miras el gasto queda en otra cuenta.
- **Arreglo:** Usar en la web la última cuenta usada y el filtro activo; precargar el destino si solo hay dos cuentas.
- **Código iPhone:** `Yala/App/ViewModels/NewTransactionViewModel.swift:487-541`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:162`, `webapp/src/client/app/Apuntar.tsx:185-188`

### Al elegir una descripción sugerida, la web cambia lo que ya habías puesto (NUEVO-13, media)

- **En el iPhone:** Rellena cuenta, categoría y etiquetas solo si todos tus registros con ese texto coinciden, y no toca lo que ya elegiste.
- **En la web:** Pone la categoría y la cuenta del último registro con ese texto, aunque ya hubieras elegido otras, y no pone etiquetas.
- **Ejemplo, y prueba de cierre:** Eliges Efectivo, escribes «Uber» y tocas la sugerencia. El último Uber fue con BCP: la web cambia la cuenta a BCP; la app deja Efectivo.
- **Arreglo:** Aplicar en la web la regla de la app: solo si coinciden y sin pisar lo elegido, con etiquetas.
- **Código iPhone:** `Yala/App/ViewModels/NewTransactionViewModel.swift:103-148`
- **Código Web:** `webapp/src/client/app/Apuntar.tsx:262-269`, `webapp/src/client/app/apuntar/sugerencias.ts:78-90`

### La web dice «Elegir en el iPhone» donde debería decir «Sin categoría» (NUEVO-26, baja)

- **En el iPhone:** No existe esa opción: la categoría es obligatoria.
- **En la web:** La primera opción de la lista es «Elegir en el iPhone», aunque el registro ya se guarda directo.
- **Arreglo:** Cambiar el texto, o quitar la opción si la categoría pasa a ser obligatoria.
- **Nota:** Ya anotado en el ticket del repaso final del 28-dic.
- **Código iPhone:** `Yala/App/ViewModels/NewTransactionViewModel.swift:543-549`, `Yala/App/Views/Transactions/NewTransactionView.swift:1273`
- **Código Web:** `webapp/src/client/app/apuntar/SelectorCategoria.tsx:204`, `webapp/src/client/i18n/es.ts:130`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución

Hecho en la web (YAL-825). Decisiones de Jürgen del 29-dic: en el menú de moneda, primero «Tus cuentas» y debajo «Otras monedas».

- NUEVO-01: una moneda de tus cuentas pasa a la cuenta que la tiene (la línea de su tarjeta, si es una tarjeta); otra deja el gasto en la elegida.
- NUEVO-02 y 26: la categoría es obligatoria en la hoja, en «Registrar ahora», en la captura con IA y en el servidor. «Sin categoría» queda solo al editar uno que ya no la tenía, en un borrador de la Bandeja y en un favorito.
- NUEVO-10 y 11: «≈ S/…», tipo de cambio editable y «Llegan» calculado.
- NUEVO-12 y 13: la cuenta del filtro o la última usada, y una sugerencia no pisa lo elegido.

Pruebas: `webapp/test/paridad-nuevo-registro-y-montos/hoja.test.ts` y `guardar.test.ts`.
