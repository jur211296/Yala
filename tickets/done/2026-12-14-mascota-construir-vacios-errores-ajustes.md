---
id: 2026-12-14-mascota-construir-vacios-errores-ajustes
status: done
priority: medium
area: design-system
created: 2026-12-14
updated: 2026-12-15
card: YAL-452
source: "Pieza 6 de 11 de la construcción de la mascota Yala IA (ticket 2026-12-14-mascota-yala-construir, card YAL-439). Decisiones finales de Jürgen del 14-dic-2026: puntos 15, 23, 24 y 25 OK."
---

# Mascota Yala IA en pantallas vacías, carga lenta, errores y Ajustes › Yala IA

Card: [YAL-452](https://linear.app/yala-pe/issue/YAL-452). Depende de la pieza 1 (componente, card YAL-447).

## Hecho cuando

- [x] 15 · Pantallas vacías: la Gota con cara de «Ayuda» en el sitio del icono gris; la tarjeta de Saldo sin registros dice «Aquí verás cómo va tu saldo cuando registres tu primer gasto.» y lleva «Registrar un gasto». Se va con el primer dato.
- [x] 23 · Carga: nada al principio; pasados 10 s, la Gota en el esqueleto con «Traigo tus datos de iCloud; puede tardar un poco.»
- [x] 24 · Errores que no son tuyos: cara de «Uy» en el sitio del triángulo, con el texto de hoy. Nunca en errores de formulario.
- [x] 25 · Ajustes › Personalización › Yala IA: saludo, «Mostrar a Yala IA», nombre que se ve y no se edita, «Dónde aparece» con tres interruptores y el pie.
- [x] Apagar «Vacíos, errores y carga» devuelve las tres pantallas a como estaban; apagar «Mostrar a Yala IA» apaga todo menos la IA misma.
- [x] Textos en los 16 idiomas (tabla `MascotaVacios`), pruebas en `YalaTests/MascotaVacios/`.
- [x] Color y accesorio: fuera, en su card ([YAL-464](https://linear.app/yala-pe/issue/YAL-464)).

## Resolución (2026-12-15)

**Qué cambia para quien usa la app.** En las pantallas vacías, la Gota ocupa el sitio del icono gris, quieta y con cara
de «Ayuda». La tarjeta de Saldo del Panel, sin ningún registro, dice «Aquí verás cómo va tu saldo cuando registres tu
primer gasto.» y lleva «Registrar un gasto», que abre el formulario; con el primer registro vuelve la gráfica. Si la
carga del Panel tarda más de 10 s, la Gota sale en el esqueleto con «Traigo tus datos de iCloud; puede tardar un poco.»
Cuando no se pueden leer los registros, la Gota pone cara de «Uy» en el sitio del triángulo, con el texto de siempre.
En Ajustes › Personalización › Yala IA: saludo, «Mostrar a Yala IA», el nombre (se ve y no se edita), «Dónde aparece»
con «Vacíos, errores y carga», «Presupuestos e hitos» y «Grupos», y el pie. Con «Vacíos, errores y carga» apagado, las
tres pantallas quedan como antes; con «Mostrar a Yala IA» apagado, los tres sitios quedan desactivados.

**Pruebas.** Unitarias: `MascotaVaciosTests` (caras por icono, cara pedida o ninguna, cableado de las tres pantallas,
interruptores, persistencia, la tarjeta de Saldo solo sin registros, la espera de 10 s, las 11 claves en los 16
idiomas). Interfaz: `MascotaVaciosCapturasUITests` (los cuatro sitios, claro y oscuro; con `YALA_MASCOTA_OFF=1`, el
«antes» con el interruptor apagado).

**Capturas** (Yala Dev, iPhone 17 Pro, iOS 27.2): `~/Claude/entregas/2026-12-15-mascota-construir-vacios-errores-ajustes/evidencia/`,
`antes-*` y `despues-*` de los puntos 15, 23, 24 y 25, claro y oscuro.

### Decidido sin consultar

- **La Gota sale en todos los vacíos que usan `YalaEmptyState`**, no solo en la tarjeta de Saldo: el punto 15 hablaba
  del sitio del icono gris, y ese sitio es el componente común. Quieta (una sola animada por pantalla). 44 pt en las
  tarjetas del Panel, 56 pt en el resto.
- **La cara de «Uy» sale sola donde el icono del vacío es un aviso** (`exclamationmark…`): además de Registros, el error
  de carga de Metas y el de compartir el resumen de un grupo, sin tocarlos.
- **El texto y el botón, solo en la tarjeta de Saldo y solo sin ningún registro** (no con registros fuera del período).
  Amplía el `toca:` a `TrendsCarouselWidget.swift`.
- **En un grupo saldado, sin Gota en el vacío de saldos** (`GroupBalancesView.swift`, fuera del `toca:`): ahí ya sale
  «Cuentas claras» de la pieza de Grupos.
- **La carga lenta, solo en `PanelDataShapeSkeleton`** (el esqueleto con la forma de los datos de antes).
- **`SyncStatusBanner` no se tocó**: es una píldora de vidrio sin maqueta para la Gota.
- **Ajustes de Yala IA se abre desde Personalización**, en su propia sección antes de «El botón de Yala IA». La Gota del
  saludo, animada y a 64 pt (el tope de la pieza 1).
- **Color y accesorio**: no se construyen; card YAL-464.

### Saltado o asumido sin preguntar

- **El esqueleto de primera vez** (instalación nueva restaurando de iCloud) no dice nada a los 10 s: no tenía maqueta.
  Es justo el caso donde más tarda; queda para decidir.
- **«iCloud» en la frase de carga** puede no ser exacto si los datos viven en la cuenta de Yala (decisión 51 de 2.3).
- El gate pasó del tope de 30 min de pruebas de interfaz del encargo (capturas ~13 min + gate ~30 min).
- Sin QA en el iPhone: todo se ve en el simulador.

### Lección

- Un `xcodebuild` de `pruebas-rapidas.sh compilar` a 0 % de CPU no está colgado: compilan sus hijos y el log de la
  sesión solo enseña el aviso de `perl`. Se mira `.deriveddata/pruebas-rapidas/pruebas-rapidas/logs/compilar-*.log`
  antes de matarlo (aquí se mató a los 11 min y costó otros 16 de compilación).
