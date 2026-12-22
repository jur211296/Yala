Yala
# Maqueta interactiva: estado vacío de Bandeja y mascota en pantallas de espera
---
card: YAL-706
cierre: cierras-tu
esfuerzo: high
release: no
escrito: 2026-12-22
pruebas-ui: no
toca: docs/propuestas/2026-12-22-maquetas-bandeja-y-esperas/
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolarlo ese día y pidió expresamente que esta sesión **no cierre**.

**MODO MANUAL, pedido explícitamente por Jürgen (22-dic-2026): esta sesión NO cierra sola, NO ejecuta `/cerrar-total` y no hay cierre final sin el GO de Jürgen.** Entrega el enlace al artifact interactivo y **quédate abierta esperando a Jürgen en la app de Claude**, para que él te haga comentarios directo ahí mismo y tú iteres el artifact en vivo hasta que apruebe cómo va a quedar realmente.

Pedido textual de Jürgen: «sobre la tercera quiero la maqueta, pero quiero el artifact como design vivo, en Claude, y que la sesión no cierre, para yo poder hacerle todos los comentarios a él mismo y no tener que volver otra vez sesión para corregir algunas cosas. Que la maqueta sea interactiva, clara, fiel, usando los componentes reales de la aplicación, y que yo pueda ahí mismo hacer comentarios y que pueda iterar y mostrarme cómo va a quedar realmente.»

**Esta sesión NO modifica código de la app iOS.** Es diseño y maqueta viva.

## Contexto

Jürgen probó la build 7 de 2.4 el 22-dic y mandó dos cosas:

1. Captura del estado vacío de la Bandeja de Entrada: «No me encanta este diseño, se ve medio vacío, tosco, no tan bonito». Hoy `Yala/App/Views/Inbox/BandejaEncabezado/BandejaVaciaConMascota.swift` reutiliza `GotaQueHabla` (la Gota grande a la izquierda con su globo), pensada para hablar dentro de una pantalla, y queda suelta en tanto espacio negro. Además, en el texto falta la tilde en «apunté» y no menciona el correo: en `origin/2.4`, `Yala/Resources/es-419.lproj/MascotaBandeja.strings` dice «Aquí llega lo que apunté por ti: voz, fotos, Apple Pay y pagos que vencen. Revísalo y guárdalo.»; revisa qué texto se ve realmente en la build y corrígelo en la maqueta (tilde en «apunté» y sumar «correo» entre las fuentes).
2. Captura de la espera por pasos de «Conciliar con tu banco» («Comparando 11 de nov. – 10 de dic.», `Yala/App/Views/Accounts/Conciliador/ConciliadorLecturaView.swift`): «En este tipo de animaciones con tiempos podría aparecer la mascota, a lo largo de la app».

## Qué se pide

Un solo **artifact visual interactivo de Claude** (design vivo) con dos partes:

### A. Estado vacío de la Bandeja de Entrada
- 2 o 3 opciones navegables y comparables, en el modo oscuro real de Yala (y también claro si cambia algo), dentro de un marco de iPhone.
- Que llene mejor el espacio, se vea cuidado y propio de Yala, sin quedar suelto.
- Copy corregido: tilde en «apunté» y «correo» entre las fuentes.

### B. Mascota en pantallas de espera por pasos
- 2 o 3 opciones de cómo acompaña la mascota el progreso en esperas por pasos como la de conciliación, con los pasos avanzando de verdad (interactivo: poder avanzar, pausar o repetir los pasos y ver la animación).
- Un relevamiento breve dentro del artifact de en qué otras pantallas de espera de la app conviene aplicar la mascota (lectura de boletas, fotos, importaciones, activar la nube, etc.), con la pantalla y el motivo.

### Fidelidad
- Usa los **componentes reales y tokens del Design System de Yala**: colores de fondo y superficie (`Yala/App/Theme/DesignTokens.swift`, `ThemeColor.swift`, `YalaTheme.swift`), tipografía, espaciados, radios, bordes, chips, barras y encabezado reales de la Bandeja (`Yala/App/Views/Inbox/`).
- La gota real de la mascota: parte de `Yala/App/DesignSystem/Mascota/` (`GotaQueHabla.swift`, `MascotaArnes.swift`, `MascotaGota.swift`, `MascotaDibujo.swift`, `MascotaPose.swift`, `MascotaPaleta.swift`) y reprodúcela fiel en SVG/CSS con sus animaciones. Nunca reuses capturas viejas ni textos superpuestos sobre capturas.
- Junto a cada opción, el estado actual («hoy») reconstruido con los mismos componentes, para comparar.
- Cada opción con su nombre, una línea de por qué, y un espacio para que Jürgen comente ahí mismo; recomendada marcada.
- Deja copia del artifact en `docs/propuestas/2026-12-22-maquetas-bandeja-y-esperas/` (por ejemplo `index.html` y la fuente), y actualízala en cada vuelta.

### Mobbin (regla dura de diseño)
Antes de proponer, consulta Mobbin (conector Mobbin) como referencia: estados vacíos y pantallas de progreso o carga paso a paso en apps fintech e iOS de primer nivel. Incluye en el artifact unas pocas referencias con su enlace y qué tomaste de cada una. Si Mobbin no está disponible, dilo en la entrega y usa búsqueda web.

## Mientras esperas a Jürgen
- Entrega el enlace al artifact, explica en pocas líneas cada opción y pregúntale qué quiere cambiar.
- Con cada tanda de comentarios, itera el mismo artifact (o una versión nueva enlazada si hace falta), dile qué cambió y vuelve a esperar. No cierres.
- No abras PR de código de la app. Si guardas la copia en el repo, que sea solo dentro de `docs/propuestas/2026-12-22-maquetas-bandeja-y-esperas/`, en tu rama, sin mergear hasta que Jürgen lo pida.
- No dejes simuladores booteados ni navegadores de más mientras esperas.

## Qué NO hay que tocar
- Código de la app, pruebas, recursos, reglas y CI.
- El cruce de correo con gastos de grupo y la fila «Ciclo» (van en otra sesión).
- No encoles sesiones ni crees cards.

## Reglas de trabajo
- Versión **2.4**: base `origin/2.4`.
- Commits **sin firma de IA**. Español neutro latinoamericano en todo texto visible.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada.

## Cierre
**No cierres por tu cuenta.** No ejecutes `/cerrar-total` hasta que Jürgen diga explícitamente que terminó y dé el GO. Cuando eso pase, si hay que dejar nota, usa el prefijo `maquetas-` (por ejemplo `tickets/done/maquetas-bandeja-y-esperas.md`) y cierra según lo que él indique.
