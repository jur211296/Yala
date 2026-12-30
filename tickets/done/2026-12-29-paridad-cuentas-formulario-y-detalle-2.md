---
id: 2026-12-29-paridad-cuentas-formulario-y-detalle-2
status: done
priority: low
area: "web, accounts"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/CuentaDetalle.tsx
  - webapp/src/client/app/formulario.tsx
  - webapp/src/client/i18n/areas/cuentas.ts
---
# Paridad app y web: Cuentas: crear con ayuda y ver el detalle (2 de 2)

**Qué gana la persona.** Asistente, número de cuenta, gráfica de entradas y salidas y los mismos textos.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cuentas-formulario-y-detalle-2`: ahí está cada diferencia con su captura.

## Arreglos

### La app crea la cuenta con preguntas paso a paso (CTA-32, baja)

- **En el iPhone:** Asistente: tipo, moneda, nombre propuesto, saldo, días de la tarjeta, aviso y resumen, con «Usar formulario».
- **En la web:** Un formulario directo.
- **Arreglo:** Decidir si la web quiere el asistente; el resultado es el mismo.
- **Código iPhone:** `Yala/App/Views/Accounts/AsistenteCuenta/NuevaCuentaHoja.swift:12`, `Yala/App/Views/Accounts/AsistenteCuenta/AsistenteCuentaLogica.swift:42`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:608`

### Los colores de una cuenta no son los mismos y la web no deja elegir uno propio (CTA-33, baja)

- **En el iPhone:** 7 colores y uno personalizado.
- **En la web:** 12 colores distintos, sin personalizado. Si la cuenta tiene un color de la app, ninguno sale marcado.
- **Ejemplo, y prueba de cierre:** Una cuenta creada en la app con #FF0080 no tiene su color entre los de la web.
- **Arreglo:** Usar la paleta de la app y añadir un color propio.
- **Nota:** Pasa igual en categorías (15 colores y uno propio en la app) y etiquetas.
- **Código iPhone:** `Yala/App/ViewModels/Accounts/AccountFormViewModel.swift:857`
- **Código Web:** `webapp/src/client/app/formulario.tsx:19`

### La lista de monedas solo enseña códigos (CTA-46, baja)

- **En el iPhone:** Propone tu moneda principal y las secundarias, y «Otra moneda» para el resto. Al guardar en otra moneda ofrece verla como secundaria.
- **En la web:** Una lista de códigos sin nombre: PEN, USD…
- **Arreglo:** Poner arriba las tuyas, con nombre, y ofrecer la secundaria tras guardar.
- **Código iPhone:** `Yala/App/Views/Accounts/AsistenteCuenta/AsistenteCuentaLogica.swift:144`, `Yala/App/ViewModels/Accounts/AccountFormViewModel.swift:1467`
- **Código Web:** `webapp/src/client/app/CuentaDetalle.tsx:706`

### Varios textos no dicen lo mismo (CTA-48, baja)

- **En el iPhone:** «Avisarme antes de pagar», «Cuándo», «Sin definir», «Límite de la tarjeta», «Excluir de las estadísticas», «Desarchivar».
- **En la web:** «Avisarme antes del pago», «Cuándo avisar», «Sin día de corte», «Límite», «No contar en estadísticas», «Sacar del archivo».
- **Arreglo:** Usar en la web los textos de la app.
- **Código iPhone:** `Yala/Resources/es.lproj/Localizable.strings:1432`, `Yala/Resources/es.lproj/Localizable.strings:8769`, `Yala/Resources/es.lproj/Localizable.strings:336`
- **Código Web:** `webapp/src/client/i18n/areas/cuentas.ts:31`, `webapp/src/client/i18n/areas/cuentas.ts:29`, `webapp/src/client/i18n/areas/cuentas.ts:25`, `webapp/src/client/i18n/areas/cuentas.ts:48`

### La app explica qué pasa al archivar; la web pide un segundo toque (CTA-49, baja)

- **En el iPhone:** Un interruptor con el aviso de que deja de sumar en tu saldo y conserva su historial.
- **En la web:** «Archivar» cambia a «Toca otra vez para archivar», sin explicar el efecto.
- **Arreglo:** Añadir la explicación junto al segundo toque.
- **Código iPhone:** `Yala/App/Views/Accounts/AccountFormView.swift:1044`
- **Código Web:** `webapp/src/client/i18n/areas/cuentas.ts:47`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-869)

- **CTA-32.** Decidido por Jürgen (30-dic-2026): sí. «Nueva cuenta» va paso a paso, con las mismas preguntas del iPhone, desde Cuentas y desde el Panel. «Usar formulario» lleva al de siempre, y Apuntar y Yala IA siguen abriendo el formulario, como en la app.
- **CTA-33.** Los siete colores de la app y «Otro color». Las categorías y etiquetas también tienen los suyos (15) y el propio.
- **CTA-46.** Las monedas llevan nombre, con las tuyas arriba. Tras guardar en otra moneda se ofrece verla en tu Panel.
- **CTA-48.** Los textos son los de la app.
- **CTA-49.** Archivar explica qué pasa antes del segundo toque.

Pruebas: `webapp/test/paridad3-cuentas/`. Capturas: `capturas/2026-12-30-paridad3-cuentas/`. Se ve cuando Dan despliegue la web.
