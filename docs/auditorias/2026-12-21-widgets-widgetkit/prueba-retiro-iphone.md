**NO PASA**

# Prueba previa al recorte: ¿un widget retirado sigue al día y deja de ofrecerse?

Card YAL-687 · 22-dic-2026 · app mínima aparte (`com.jur.pruebaretiro`), sin tocar Yala. Capturas:
`capturas/2026-12-22-prueba-retiro-iphone/`.

- **Sigue al día: sí.** En iPhone real y en simulador, en inicio y en pantalla bloqueada, también tras reiniciar.
- **Deja de ofrecerse: no.** En inicio pasa a «Otro», al final de la galería, y desde ahí se puede agregar. En la
  pantalla bloqueada se ofrece igual que antes.

Corrige la auditoría (`README.md`, «Cómo retirarlos sin dejar cifras viejas»): decía que el ocultado «ya no se ofrece a
nadie más». Solo miró la página de la app, no «Otro».

## Resultado por caso

| Dónde | Pantalla | iOS | Sigue puesto al actualizar | Cambia con el dato | Tras reiniciar | ¿Se ofrece en la galería? |
|---|---|---|---|---|---|---|
| iPhone 14 | Inicio (pequeño) | 27.2.1 | Sí | 101 → 202 | Sí: 202, y luego 303 | **Sí, en «Otro»**; no en la página de la app |
| iPhone 14 | Bloqueada (círculo) | 27.2.1 | Sí | 101 → 202 | Sí: 202, y luego 303 | **Sí, igual que antes** |
| iPhone 14 | Bloqueada (rectángulo) | 27.2.1 | Sí | 101 → 202 | Sí: 202, y luego 303 | **Sí, igual que antes** |
| Simulador iPhone 17 Pro | Inicio (pequeño) | 27.2 | Sí | 101 → 202 | Sí: 202, y luego 303 | **Sí, en «Otros»**; no en la página de la app |
| Simulador iPhone 17 Pro | Bloqueada (círculo y rectángulo) | 27.2 | Sí | 101 → 202 | Sí: 303 | **Sí, igual que antes**, también tras reiniciar |

En los dos aparatos había un widget de control que nunca se ocultó («Queda») y se comportó como se esperaba. El 303 de la
pantalla bloqueada del iPhone se vio con el teléfono bloqueado con código.

## Cómo se hizo

1. Versión 1 con tres widgets a la vista (inicio pequeño, círculo, rectángulo) más el de control; se ponen los cuatro.
2. Versión 2 instalada encima. Los tres llevan
   `.disfavoredLocations([.homeScreen, .lockScreen, .standBy, .iPhoneWidgetsOnMac, .carPlay], for: [su familia])`.
3. Se mira sin abrir la app; se cambia el dato a 202; se miran las dos galerías; se reinicia; se cambia a 303.

Apple documenta que ese modificador manda el widget a la sección «Other» de la galería. No dice que lo oculte ni menciona
los tamaños de pantalla bloqueada: <https://developer.apple.com/documentation/swiftui/widgetconfiguration/disfavoredlocations(_:for:)>.

## Sin probar

- La galería bloqueada del iPhone **después** de reiniciar (en el simulador se repitió y salió igual).
- iPad, StandBy, CarPlay, widgets del iPhone en la Mac, y versiones de iOS anteriores a la 27.2.
- Tamaños de inicio distintos del pequeño.
- Borrar un widget de la pantalla **bloqueada**: la auditoría midió el congelado solo en inicio.

## Decisión para Jürgen: cómo sigue el recorte

| Opción | Pantalla de inicio | Pantalla bloqueada | Costo |
|---|---|---|---|
| **A (recomendada)** | De 15 a 8. Los retirados quedan en «Otro» | Los cuatro de hoy siguen aparte: cambia la decisión 2A por la 2B | Quien baje hasta «Otro» todavía los encuentra |
| B · Tal como se aprobó | Igual que A | Pasan a ser un tamaño de su widget, y los cuatro viejos se siguen ofreciendo al lado | La galería bloqueada pasa de 4 a 8, con repetidos, durante varias versiones |
| C · Borrarlos | Salen del todo | Salen del todo | A quien los tenga puestos se le congelan con una cifra vieja |

**Por qué A:** cumple lo que importaba, que nadie se quede con una cifra vieja, y no llena de repetidos la pantalla
bloqueada. Cuando el conteo de widgets puestos diga que casi nadie usa los retirados, se borran.

Con A cambian dos piezas: la de Gastos y Saldo (YAL-692) y la de Presupuestos y Pagos (YAL-693) no agregan tamaños de
pantalla bloqueada. Las siete piezas piden «PASA» en este archivo para arrancar: hay que ajustar esa condición al decidir.

## Lo que Jürgen aprobó el 22-dic, antes de esta prueba

1. **Recorte (1B):** de 15 a 8 widgets, con Registrar primero.
2. **Pantalla bloqueada (2A):** un tamaño más de su widget. **Es la que esta prueba pone en duda.**
3. **Tarjeta en vivo de presupuesto (3A):** se quita y queda la notificación. Sustituye lo aprobado el 8-dic.
4. **Ojo de ocultar montos (4A):** los widgets lo obedecen.
5. **Medir widgets puestos (5A):** en la misma versión del recorte.
