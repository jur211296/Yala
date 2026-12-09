---
id: 2026-12-08-tutoriales-2-4-parte-2
status: done
priority: medium
area: onboarding
created: 2026-12-08
updated: 2026-12-08
source: Encargo «Tutoriales y guías 2.4 (parte 2 de 3)». Card tablero-bienvenida-proponer-importar-el-ultimo-e-36m1. Diseño y criterios en tickets/backlog/2026-12-07-maquetas-tutoriales-2-4.md (sección 2) y docs/propuestas/tutoriales-2-4/.
---
# Tutoriales y guías 2.4, parte 2: importar el último estado de cuenta al terminar la bienvenida

## Qué cambia para la persona

- Al llegar al Panel por primera vez, justo después de la bienvenida, se abre **«Empieza con tu último mes»**: elige
  «PDF del banco» (también con contraseña) o «Excel o CSV», o sale con «No lo tengo a mano» o «Empezar en blanco».
- Tres pasos con el patrón de las guías de Integraciones: «Salir», «x de 3» y las rayitas arriba; «‹ Atrás» y el botón
  de seguir abajo; «¿Tienes problemas?».
- Yala lee el PDF página a página («Leyendo la página 2 de 3», «Leí 8 registros»). Si una página no se lee, dice cuáles
  sí y ofrece «Seguir con los N» o «Volver a leer la página 3» (solo esa). Con contraseña, la hoja de siempre.
- **«Esto leí»**: «Creamos tu cuenta» (nombre, tipo y el saldo que dice el estado de cuenta) y la lista de siempre, por
  día, ya marcada. «Guardar los N» o «Mejor a la Bandeja, los reviso después». La lista solo da por listo lo que tiene
  cuenta, así que la cuenta se crea al entrar en «Esto leí» con lo propuesto y se confirma al guardar; si la persona
  vuelve atrás o sale sin guardar, se retiran la cuenta y lo leído, y «Crea tu primera cuenta» vuelve a pendiente.
- Termina con la celebración y el Panel con la cuenta creada y su saldo; Primeros pasos queda en «2 de 7».
- «No lo tengo a mano» › «Recuérdamelo mañana» deja el aviso «¿Traes tu último estado de cuenta?» arriba del Panel vacío;
  se va con el primer registro y vuelve a abrir el paso.
- Sin Pro, la primera lectura de PDF va de regalo; la segunda abre la oferta de Pro. Excel y CSV, siempre.
- Con texto de accesibilidad los botones de abajo van uno debajo del otro, con el texto corto del patrón de Integraciones
  («Siguiente», «Guardar»), y «Mejor a la Bandeja» pasa al final del contenido.

## Lo que quedó fuera (y por qué)

- **El banco, los últimos 4 dígitos y el saldo no se leen solos**: la lectura de fotos (`photo.read`) solo devuelve
  movimientos. La persona escribe el saldo (opcional). **Para Dan**: que `photo.read`, cuando la imagen es un estado de
  cuenta, devuelva además `statement: { bank, accountType, accountLast4, closingBalance, closingDate, currency }`; en la
  app, añadir esos campos opcionales a `VisionResponse` (fuera de este encargo) y prellenar la tarjeta.
- **El paso lo abre el Panel**, no la bienvenida: la bienvenida nueva termina en `WelcomeConversationView` /
  `ContentView`, fuera del `toca:`. Se ve el Panel un instante antes de que suba la pantalla. Mejora posible: presentarlo
  desde el final de la conversación.
- **Excel o CSV usan las columnas de Yala** (la importación de hoy). El Excel propio de cada banco no se lee todavía.
- **Sin notificación** con «Recuérdamelo mañana»: el aviso sale en el Panel.

## Encontrado

- La biblioteca de la parte 1 marca «Importa un estado de cuenta» como «Pronto»: conectarla con este paso
  (`Importar24Apertura.shared.pedir()`) es una línea en su catálogo.
- Los botones de abajo de las guías de Integraciones (`IntegracionGuiaView`) usan el mismo `ViewThatFits`, que a AX5 da la
  fila por buena y corta el texto del botón; aquí se apilan con texto de accesibilidad.
- Excel o CSV: la importación de hoy solo lee las columnas de Yala; el archivo propio de cada banco no.

## Pruebas

- Unit `YalaTests/Importar24/` (lógica, lector del PDF inventado, guardado con cuenta, saldo y Primeros pasos) y
  `PDFDocumentCurrencyTests` (herencia de moneda).
- XCUITest `YalaUITests/Importar24/Importar24UITests` con un estado de cuenta inventado y lecturas sembradas, sin IA.
- Device-QA en el iPhone 14: pendiente (no bloquea), con un PDF inventado.
