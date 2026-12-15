---
id: 2026-12-14-mascota-construir-bienvenida-primeros-pasos
status: done
priority: medium
area: onboarding
created: 2026-12-15
updated: 2026-12-15
card: YAL-451
source: Pieza 5 de 11 de la construcción de la mascota (ticket 2026-12-14-mascota-yala-construir, card YAL-439). Card YAL-451 (https://linear.app/yala-pe/issue/YAL-451/mascota-yala-ia-en-la-bienvenida-primeros-pasos-y-el-primer-registro).
---
# Mascota Yala IA en la bienvenida, Primeros pasos y el primer registro

Card: [YAL-451](https://linear.app/yala-pe/issue/YAL-451/mascota-yala-ia-en-la-bienvenida-primeros-pasos-y-el-primer-registro).
Pieza 5 de 11 de [YAL-439](https://linear.app/yala-pe/issue/YAL-439). Puntos 1, 2 y 7 de las maquetas (tercera vuelta).

## Qué se hizo

- **Bienvenida (punto 1).** En la conversación de bienvenida, la Gota sustituye al círculo de la chispa, el nombre
  dice «Yala IA» y el saludo «¡Hola! Soy Yala IA.». Saluda un ciclo (4,8 s) la primera vez y se queda quieta. El resto
  de la pantalla no cambia.
- **Primeros pasos (punto 2).** Encima de «Hola» (paso 1) o del mazo (los demás), una línea por paso: la Gota chica y
  una burbuja de una frase. Sale mientras el mazo está en el Panel y se va con él. Siete líneas, una por paso del mazo.
- **Primer registro (punto 7).** En la pantalla de éxito, la Gota encima de la cifra y «Tu primer registro quedó
  guardado» en el sitio de «Gasto guardado», solo con el primer registro.
- **Textos** en la tabla `MascotaBienvenida` de los 16 idiomas (`L10n+MascotaBienvenida.swift`); es-AR con voseo,
  es-ES con su vocabulario, es-419 neutro.
- **Apagada** (Ajustes › Personalización › Yala IA), las tres pantallas quedan como hoy. Con Reducir movimiento, la
  Gota quieta. Para VoiceOver es decoración. Sin cifras en ningún texto nuevo.
- **Pruebas:** `YalaTests/MascotaBienvenida/MascotaBienvenidaTests` (criterio del primer registro con transferencia y
  reinstalación, la línea por paso y cuándo se calla, las 9 claves en los 16 idiomas, los textos de las maquetas y el
  cableado de las tres pantallas).

## Capturas

Simulador iPhone 17 Pro, Yala Dev, en `~/Claude/entregas/2026-12-15-mascota-construir-bienvenida-primeros-pasos/evidencia/`:
bienvenida (oscuro y claro), Primeros pasos paso 1 y paso 3 (claro y oscuro), primer registro (claro y oscuro), las
variantes apagadas (`antes-*`) y la bienvenida con Reducir movimiento (tres fotogramas iguales en 1,2 s).

## Decidido sin consultar

- **Las siete líneas** (es-419): cuenta «Con tus cuentas sé de dónde sale cada gasto.» (la del encargo) · registrar
  «Con cada registro te muestro en qué se va tu dinero.» · presupuesto «Con un presupuesto te aviso antes de que te
  pases.» · pagos «Con tus pagos fijos te recuerdo antes de cada vencimiento.» · grupos «En un grupo llevo la cuenta de
  quién puso qué.» · gráficas «Aquí te muestro a dónde se va tu dinero.» · inicio «Desde tu pantalla de inicio registras
  sin abrir Yala.». Las prácticas de voz y foto no llevan línea.
- **La línea de Primeros pasos con texto de accesibilidad no sale.** El encargo pedía que la burbuja bajara a su línea;
  con ella, el mazo empezaba por debajo de media pantalla y caían los dos casos del saludo de `Finde23PulidoUITests`
  (regla de Jürgen). Medido: sin la línea, verdes; con la línea grande, 441 y 469 pt contra un máximo de 437. A tamaño
  normal va con la Gota chica (28 pt, cara `ayuda`, quieta) y pegada a «Hola».
- **Primer registro:** el contador del dispositivo vale 1 y el almacén no tiene más registros que el recién guardado
  (2 si es transferencia). Así una reinstalación con historial de iCloud no lo enseña. La Gota va a 64 pt (el tope) y
  animada: es la única de la pantalla.
- **Bienvenida:** Gota de 40 pt con el cuerpo índigo fijo, como el resto de la bienvenida, que no cambia con el tema.
  Sale también en la conversación de activar la parte personal, que es la misma vista.

## Saltado o asumido sin preguntar

- **«Saluda moviendo la mano»:** el componente base no tiene mano y no se modifica; se usa su estado `bienvenida` (un
  salto con chispas). Queda para la pieza base si se quiere la mano.
- **Ampliaciones del toca:** `WelcomeConversationView.swift` (es la bienvenida real; `WelcomeHeroView`,
  `WelcomeChooserView` y `PanelHeroSection` no se tocaron) y una línea en `PanelView.swift` (donde vive «Hola»).
- **Las capturas «antes»** son las mismas pantallas con la mascota apagada, que es el código de hoy; no se compiló la
  base aparte.
- **Interfaz del gate:** corrieron las 12 clases que eligió el script; tras compactar la línea solo se repitió
  `Finde23PulidoUITests` (las otras 11 pasaron con la línea más grande). 210 clases quedaron fuera por el techo de 30 min.
- El segundo registro («Gasto guardado» sin Gota) lo fijan las pruebas; no se capturó.

## Encontrado

- Nada nuevo fuera del encargo.

## Lección

- Una línea encima del mazo cuesta su alto más el hueco del contenedor (`xl`). Achicar la gota no movió nada porque la
  burbuja, a dos líneas, ya medía lo mismo: hay que mirar qué fija el alto antes de recortar.
