# Auditoría de los widgets de iOS: qué quitar, fusionar y mejorar

Card YAL-680 · medido el 22-dic-2026 sobre `2.4` (d41d325c8) · **solo propuesta: no se tocó código**.

Versión visual, con las decisiones para marcar: https://claude.ai/artifact/BB2t3mUn3jgPQs5uuvTap1
(fuente: `propuesta.html`, en esta carpeta; se abre en local). Capturas: `capturas/2026-12-21-auditoria-widgets-widgetkit/`.

## Conclusión

De **15 widgets a 8** en la pantalla de inicio y de **26 páginas de galería a 19**, con «Registrar» primero (hoy hay que
pasar 22 páginas para llegar a él). Lo que se junta no se pierde: pasa a ser un tamaño o una opción del que queda. Los
cuatro de la pantalla bloqueada pasan a ser un tamaño más de su widget. Los tres botones del Centro de Control siguen.
De las cinco tarjetas en vivo, sale la de presupuesto.

## Datos de uso: casi no hay

La única fuente es el evento `use`/`widget` de la telemetría propia (tabla `daily` del panel, leída en solo lectura).

- Cuenta **abrir la app tocando un widget**, una vez al día por aparato. Hay datos desde el 17-nov-2026.
- Semana que terminó el 21-dic: **menos de 3 aparatos**. No llega a 1 de cada 10 activos.
- **No dice** qué widget era, cuántos hay puestos, ni quién lo mira sin tocarlo. Los botones del Centro de Control no cuentan.

Con eso no se puede decir cuál se usa. **La clasificación va por utilidad esperada.** La app ya sabe leer qué widgets hay
puestos (`Tutorial24Estado.widgetsPuestos()`), pero no manda ese dato: es la decisión 5.

## Inventario y veredicto (27 piezas)

«Desde» es la fecha en que entró al código. «XL» es extragrande: en iPad, o vertical en iPhone con iOS 27.

### Pantalla de inicio (15)

| Widget | Tamaños | Desde | Qué lo distingue | Veredicto | Motivo |
|---|---|---|---|---|---|
| Saldo | S, M | 2-feb | Lo que tienes y su curva | **Mejorar** | Curva en proporción y respeto al ojo |
| Gastos | S, M | 3-feb | Lo gastado contra el mes pasado a la misma fecha | **Mejorar** | Suma ingresos y neto |
| Entradas y salidas | S, M, L, XL | 3-feb (XL 29-oct) | El neto, con ingresos y gastos en barras | **Fusionar** con Gastos | El neto ya está en Resumen del mes; en grande la gráfica no se lee |
| Categorías que más gastan | M | 3-feb | Tres categorías en lista | **Fusionar** en «En qué gastas» | Misma pregunta y mismo destino |
| Subcategorías que más gastan | M | 3-feb | Lo mismo, por subcategoría | **Fusionar** | Pasa a ser una opción |
| Categorías en círculo | L | 3-feb | Reparto del total en un aro | **Fusionar** | Pasa a ser el tamaño grande |
| Subcategorías en círculo | L | 3-feb | Lo mismo, por subcategoría | **Fusionar** | «Otros» es el trozo mayor (44 % con datos de prueba) |
| Últimos registros | M, L | 2-feb | Lista de lo apuntado, con «+» | **Fusionar** en Registrar grande | Sirve para no apuntar dos veces, justo al apuntar |
| Pagos planificados | M, L, XL | 2-feb | Próximos pagos; el único con «Ya lo pagué» | **Mejorar** | Falta el pequeño |
| Presupuestos | M, L | 2-feb | Cuánto queda o por cuánto te pasaste | **Mejorar** | Falta el pequeño |
| Grupos | M, L | 1-nov | Lo que debes y te deben | **Mantener** | Pregunta única; Grupos es el gancho |
| Resumen del mes | XL | 2-oct (iPhone 29-oct) | Saldo, categorías y presupuestos juntos | **Mantener** | Único que lo junta todo |
| Nuevo registro | S, M | 3-feb | Abre el formulario; en M, las tres vías | **Mejorar** | Pasa a «Registrar» y sube al primer lugar |
| Registrar por voz | S | 3-feb | Abre el dictado | **Fusionar** en Registrar | Opción del pequeño |
| Foto o archivo | S | 3-feb | Abre la foto | **Fusionar** en Registrar | Opción del pequeño |

### Pantalla bloqueada (4) · desde el 20-feb

| Widget | Forma | Veredicto |
|---|---|---|
| Saldo | círculo | **Fusionar**: tamaño de Saldo. Es el que más necesita respetar el ojo |
| Gastos | círculo | **Fusionar**: tamaño de Gastos |
| Presupuesto | rectángulo, círculo | **Fusionar**: tamaño de Presupuestos |
| Próximo pago | rectángulo | **Fusionar**: tamaño de Pagos planificados |

### Centro de Control (3)

Nuevo registro (1-nov), Registrar por voz (2-feb) y Foto o archivo (2-feb): **mantener**. Tres acciones distintas, sin cifras.

### Tarjetas en vivo (5) · desde el 9-dic, la del correo desde el 17-dic

| Tarjeta | Qué hace | Veredicto |
|---|---|---|
| Apple Pay | Guardar o editar el pago recién hecho | **Mantener** |
| Correo del banco | Lo mismo, cuando llega por correo | **Mantener** |
| Pago planificado | Marcar pagado el día que vence | **Mantener** |
| Voz | Dictado en curso, con reloj | **Mantener** |
| Presupuesto | Avisa al cruzar un umbral | **Quitar**: sin botones, nada cambia en vivo, corta el texto y a los 5 min repite como notificación (leído en el código, no esperado en pantalla) |

## Problemas encontrados

1. **Los widgets no respetan el ojo de ocultar montos.** Se ocultan en el Panel y siguen a la vista fuera, también en la
   pantalla bloqueada. Ningún fichero de `YalaWidgets/` lee `AppPreferences.panelAmountsHidden`.
2. **La curva de Saldo exagera.** Una baja de S/ 169 sobre S/ 79,435 (0.2 %) se dibuja como una caída de arriba abajo:
   `BalanceTrendChart.domain` se ajusta siempre al mínimo y al máximo.
3. **En Entradas y salidas L y XL, el ingreso del día 1 aplasta los gastos diarios.**
4. **Nombres que no coinciden:** «Entradas y salidas» / «Flujo neto»; «Nuevo registro» / «Registrar»; «Foto o archivo» / «Con foto».
5. **Los ejemplos de la galería no cuadran:** saldo 12,500 y 12,480; gastos 3,250 y 4,000.

## Opciones de recorte

| | Widgets | Páginas | Qué hace |
|---|---|---|---|
| Hoy | 15 | 26 | — |
| A · Solo lo repetido | 10 | 22 | Junta las cuatro de categorías y las tres de registrar |
| **B · Una pregunta, un widget** (recomendada) | **8** | **19** | Además, Entradas y salidas va a Gastos y Últimos registros a Registrar. Nuevos: Presupuestos S, Pagos S, Registrar L |
| C · Lo mínimo | 5 | 14 | Registrar, Saldo, Gastos, Presupuestos y Pagos. Se pierden Grupos, En qué gastas y Resumen del mes |

## Cómo retirarlos sin dejar cifras viejas

Probado con una app mínima aparte (iOS 27.2, simulador), con tres widgets ya puestos y luego actualizada:

| Cómo se retira | Qué le pasa al que ya estaba puesto |
|---|---|
| Sacarlo de la app | Se congela con su última cifra; al reiniciar, cuadro blanco |
| Dejarlo sin tamaños (`supportedFamilies([])`) | Igual |
| **Ocultarlo de la galería** (`disfavoredLocations`) | **Sigue vivo y al día, y ya no se ofrece a nadie más** |

Se propone la tercera vía: los retirados siguen en el código varias versiones y salen cuando el conteo de puestos lo
permita. Captura: `retiro/prueba-de-retiro.jpg`.

**Sin probar:** pantalla bloqueada y iPhone físico. Hay que probarlo antes de construir el recorte.

## Referencias

Mobbin pidió iniciar sesión, así que su filtro de widgets quedó cerrado. Se usaron sus páginas públicas (pantallas dentro
de la app, no widgets de inicio) y guías oficiales. La petición al conector de Mobbin quedó enviada; no cambia el recorte.

| App y pantalla | Qué se toma |
|---|---|
| [YNAB, guía de su widget](https://support.ynab.com/en_us/ynab-widget-for-mobile-a-guide-HJPEEQYR9.md) | Un widget; el tamaño decide si ves 1, 3 o 7. Otro, solo para registrar |
| [Copilot, «Adding Widgets»](https://help.copilot.money/en/articles/9834331-adding-widgets) | La medida: ocho widgets |
| [N26 «Homepage», Mobbin](https://mobbin.com/explore/screens/3e730b86-bbd9-4d74-a35b-40a07c3a4163) | El ojo manda sobre la cifra; acciones en fila |
| [Buddy «Financial Overview», Mobbin](https://mobbin.com/explore/screens/eddde15f-dd94-4044-9421-3e24dd09c7ff) | Ingresos, gastos y lo que queda en una sola tarjeta |
| [Revolut «Home Widgets», Mobbin](https://mobbin.com/explore/screens/552e1e2b-4f2f-4b52-bb8d-3c9c1299c0f2) | Pocos a la vista y el resto como opción |
| [Duolingo y Flighty, Mobbin](https://mobbin.com/changelog/2025-09-02-live-activities-and-widgets) | Una idea por widget; tarjeta en vivo solo para algo en curso |

## Decisiones para Jürgen

1. **Recorte:** A, **B** o C.
2. **Pantalla bloqueada:** **un tamaño más de su widget** o aparte como hoy.
3. **Tarjeta en vivo de presupuesto:** **quitarla y dejar la notificación**, al revés, o como hoy.
4. **Ojo de ocultar montos:** **los widgets lo respetan**, opción por widget, o no.
5. **Medir widgets puestos:** **en la misma versión del recorte**, dos semanas antes, o no medir.

En negrita, lo recomendado.
