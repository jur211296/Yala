---
id: 2026-12-07-maquetas-tutoriales-2-4
status: backlog
priority: medium
area: onboarding
created: 2026-12-08
updated: 2026-12-08
source: Lote P10 del roadmap 2.4 (tutoriales y guías nuevos). Diseño en docs/propuestas/tutoriales-2-4/. Cards tablero-lote-p10-tutoriales-y-guias-nuevos-cl1o (paraguas), tablero-redisenar-por-completo-los-tutoriales-y-pz9z, tablero-las-guias-coach-marks-ya-vistas-no-se-re-kags, tablero-guardar-primeros-pasos-completado-en-la-vb5f, tablero-yala-ia-guia-con-ejemplos-de-como-pedirl-o751, tablero-bienvenida-proponer-importar-el-ultimo-e-36m1 (diseño) y tablero-tutoriales-y-guias-2-4-construir-el-dise-8hkj (construir)
---
# Tutoriales y guías 2.4: biblioteca rehecha, importar en la bienvenida, guía de Yala IA y guías que no se repiten

> **Parte 1 construida el 8-dic** (la biblioteca «Aprende Yala», sección 1 de abajo): ticket
> `tickets/done/2026-12-08-tutoriales-2-4-parte-1.md`. **Parte 3 construida el 8-dic** (secciones 3 y 4: la hoja «?»
> de Yala IA y el segundo teléfono): `tickets/done/2026-12-08-tutoriales-2-4-parte-3.md`. Queda la parte 2 (bienvenida).

**Espera la elección de Jürgen.** Las maquetas están en el artifact
https://claude.ai/artifact/V7gSLPi6YCgfw227PtvkDi (fuente: `docs/propuestas/tutoriales-2-4/index.html`). La elección
se guarda en su base, colección `decisiones` (`formato`, `biblioteca`, `importar`, `guia_ia`, `segundo_telefono`; cada
documento con `opcion` y `nota`). Este ticket describe la **recomendación: A1 + L2 + I1 (con aviso I3 de respaldo) +
G1 + S2**. Si Jürgen elige otra cosa, se reescriben las secciones afectadas antes de encolarlo. Es grande (L): se
puede partir en tres lotes —biblioteca; bienvenida con importar; Yala IA y segundo teléfono— con un PR cada uno.

## Qué cambia para la persona

**1. Biblioteca (Ajustes › Tutoriales), formato A1 y lista completa.**
- La lista se titula «Aprende Yala», con una barra «Lo esencial · N de 6» y dos grupos: **Lo esencial** (Registra un
  gasto · Tus cuentas y su saldo · Conecta el correo de tu banco · Aprueba lo que llega a la Bandeja · Divide gastos
  con Grupos y Personas · Cómo pedirle cosas a Yala IA) y **Cuando lo necesites** (Presupuestos · Pagos planificados ·
  Importa un estado de cuenta · Apple Pay sin abrir Yala · Yala en tu pantalla de inicio · Tus gráficas y
  Estadísticas · Arma tu Panel · Categorías y etiquetas · Favoritos). 15 en total; hoy son 12.
- Cada fila dice cuánto lleva («Hazlo en tu app · 3 min») y su estado: **Hecho** solo cuando los datos lo prueban;
  «Esperando tu aviso» si está a medias; «Nuevo» si es nuevo en 2.4.
- Cada tutorial abre una **historia corta** de tres partes (la pieza de Primeros pasos) y luego una **guía encima de
  las pantallas reales** que señala dónde tocar, «1 de 3», «2 de 3»… Lo que pasa fuera de Yala (Gmail, Atajos) se
  explica en una tarjeta con «Abrir mi correo» y «Ya lo hice».
- **Solo felicita lo hecho.** El del correo termina en «Esperando tu primer aviso» y se marca hecho cuando llega el
  primero («¡Llegó tu primer aviso!»). Si en 2 días no llega nada, la pantalla lista las tres causas habituales y
  enseña el código de confirmación de Gmail con «Copiar código».
- Al final de la lista, «Volver a ver las guías»: las guías de cada pantalla vuelven a salir una vez.

**2. Bienvenida: importar el último estado de cuenta (I1, con I3 de respaldo).**
- Al terminar la bienvenida, una pantalla **«Empieza con tu último mes»** con dos tarjetas, «PDF del banco» (también
  con contraseña) y «Excel o CSV», y dos salidas: «No lo tengo a mano» y «Empezar en blanco».
- Lee el archivo («Leyendo 3 páginas», «Leí 41 movimientos») y enseña **«Esto leí»**: arriba, «Creamos tu cuenta:
  BCP Ahorros ••4821 · S/ 3,482.60, saldo al 30 de noviembre según tu banco», y debajo los movimientos por día, ya
  marcados. «Guardar los N» o «Mejor a la Bandeja, los reviso después».
- Llega al Panel con su mes real, y Primeros pasos queda en «2 de 7»: el paso 1 (crear la cuenta) se da por hecho.
- «No lo tengo a mano» abre una hoja con dónde buscarlo en su banco y dos botones: «Recuérdamelo mañana» (deja el
  aviso I3 en el Panel vacío: «¿Traes tu último estado de cuenta?») y «Empezar registrando a mano».
- Errores: PDF con contraseña (la hoja de contraseña y el texto de ayuda de hoy) y página ilegible («Leí 28 de las
  páginas 1 y 2» · «Seguir con los 28» o «Subir otra vez la página 3»).
- Sin Pro: leer PDF usa IA; la primera lectura va de regalo (como la prueba de Primeros pasos) y Excel o CSV siempre
  son gratis. El estado de cuenta no se guarda.

**3. Yala IA: hoja «Cómo pedirle cosas» (G1).**
- Un botón «?» arriba del chat abre una hoja con tres pestañas, **Anotar · Preguntar · Crear**. Cada una trae «Así
  funciona mejor» (ejemplos que se tocan) y «Mejor evita» (con el porqué: «Guárdalo por ahí» no dice cuánto ni en qué).
- Tocar un ejemplo lo escribe en el campo; la persona lo cambia y lo envía.
- Sin Pro, la hoja se lee igual; enviar abre la oferta de Pro. Sin conexión, el mensaje queda escrito.
- La fila «Cómo pedirle cosas a Yala IA» de la biblioteca abre esta misma hoja.

**4. Segundo teléfono: se deduce de los datos (S2).**
- Quien entra en otro teléfono con datos no vuelve a ver ninguna guía de pantalla ni Primeros pasos. Hoy la regla
  existe (`ReturningUserBeginnerTips`, desde el 22-oct) pero cubre 20 marcas y el 13-nov aun así volvieron «Arma tu
  Panel», «Tus gráficas viven en Más» y la guía de Ajustes. **Primero se mide por qué** (¿la guía sale antes de que
  lleguen los datos? ¿falta alguna marca de las guías de 2.3?) y luego se amplía a todas.
- Mientras bajan los datos, no sale ninguna guía.
- Sin datos (cuenta vacía), se ven como alguien nuevo: no hay cómo saber que ya las vio. Ese es el caso que S1
  cubriría; queda fuera.

## Qué se toca

- **Biblioteca:** `Models/TutorialCatalog.swift` (los 15, esenciales y opcionales, y una comprobación de «hecho» por
  tutorial contra los datos, no contra `UserDefaults`), `Views/Settings/TutorialsListView.swift`.
  `TutorialDetailView` y `TutorialCompletionView` se sustituyen por `Onboarding/PrimerosPasos/TutorialStoryPage.swift`
  + la guía de foco (`Tips/PlaceGuide.swift`, `PlaceGuideOverlay.swift`, `CoachMarkOverlay.swift`). Donde Primeros
  pasos ya tiene el flujo (cuenta, registrar, presupuesto, pagos, grupos, gráficas, pantalla de inicio), la biblioteca
  lo **reusa**; los nuevos son correo del banco, Bandeja, Yala IA, importar, Apple Pay, Panel, categorías y favoritos.
  Se retiran los 38 videos `tutorial-*.mp4` del paquete. Apple Pay conserva su guía por pasos (`ApplePayAutomationGuideView`).
- **Correo del banco:** el tutorial escucha la llegada del primer borrador con origen correo (`Views/Settings` del
  correo del banco y los borradores de la Bandeja) para marcarse hecho.
- **Bienvenida:** un paso nuevo al final de `WelcomeFlowContainer` que reusa la lectura de hoy (`PDFPageImport`,
  `ImageVisionService`, la importación de CSV y Excel) y la lista «Esto leí» (`Views/Image/`). Crear la cuenta con el
  saldo del extracto (`InitialBalanceService`) y dar por hecho `SetupStepID.firstAccount`. El aviso I3 en
  `PanelView` mientras no haya movimientos. Antes, el ticket `pdf-statement-pages-without-currency-pick-no-account`
  (heredar la divisa entre páginas). La lectura del estado de cuenta es la misma que usará el conciliador 2.4: se
  construye una vez.
- **Pro:** la primera lectura de PDF reusa la prueba de Primeros pasos (`FeatureGateService.enableSetupTrial(for:
  .imageInput)`).
- **Yala IA:** una hoja nueva en `Views/Chat/` abierta desde la barra de `ChatSheetView`; tocar un ejemplo rellena el
  campo. Tabla de textos propia, como `YalaIAInicio.strings`.
- **Segundo teléfono:** `Logic/ReturningUserBeginnerTips.swift` (todas las marcas de guías de 2.3, incluidas las de
  `PlaceGuide` de cada paso) y que ninguna guía salga mientras la restauración no haya terminado.
- Textos nuevos en los 16 idiomas.

## Criterios de aceptación

1. Ajustes › Tutoriales enseña 15 tutoriales en dos grupos; los 6 esenciales llevan la barra «N de 6».
2. Abrir un tutorial y salir sin hacer nada no lo marca hecho. Hacer lo que enseña (crear el presupuesto, que llegue
   el primer aviso) sí, aunque se haya hecho fuera del tutorial.
3. El tutorial del correo señala «Copiar dirección», explica el filtro, espera y se marca hecho al llegar el primer
   borrador de correo; sin aviso en 2 días enseña las tres causas y el código de Gmail.
4. Ningún tutorial enseña una pantalla que no sea la de la versión instalada (no hay capturas ni videos).
5. En la bienvenida, un PDF de ejemplo de 3 páginas termina en el Panel con la cuenta creada con su saldo, los
   movimientos guardados (o en la Bandeja) y Primeros pasos en 2 de 7.
6. «No lo tengo a mano» › «Recuérdamelo mañana» deja el aviso en el Panel vacío, que desaparece con el primer movimiento.
7. PDF con contraseña e ilegible se ven como en la maqueta. Sin Pro, la primera lectura de PDF funciona y la segunda
   abre la oferta; Excel y CSV, siempre.
8. En Yala IA, «?» abre la hoja; tocar un ejemplo lo escribe en el campo sin enviarlo.
9. Entrar en un segundo teléfono con datos: no sale ninguna guía de pantalla ni Primeros pasos, tampoco mientras los
   datos bajan.
10. Claro y oscuro, Dynamic Type hasta AX5 y VoiceOver (la historia no avanza sola con VoiceOver ni con Reducir
    movimiento, como hoy).

## Pruebas previstas

- Unit: la comprobación de «hecho» de cada tutorial contra datos sembrados; `ReturningUserBeginnerTips` con todas las
  marcas y con la restauración a medias; el paso de importar (cuenta creada, saldo, paso 1 hecho).
- XCUITest: biblioteca (15 filas, estados), el tutorial del correo con un borrador de correo sembrado
  (`-uitest-bank-mail-draft`), la bienvenida con un PDF sembrado (`-uitest-image-file` o un gancho nuevo que inyecte
  filas leídas, sin IA), la hoja de Yala IA, y el segundo teléfono con `-uitest-adopted-cloud-storage` + datos.
- Device-QA en el iPhone 14 con Yala Dev: el tutorial del correo de punta a punta con una cuenta de correo de pruebas,
  y la bienvenida con un PDF de estado de cuenta **inventado**, nunca uno real.

## Fuera de este ticket

- S1 (guardar lo visto en la cuenta, solo modo nube): queda para cuando haga falta retomar Primeros pasos a medias en
  otro teléfono sin datos.
- G2 (Yala responde a un mensaje vago con el ejemplo bien dicho): es un cambio de la instrucción de la IA en el
  gateway, que despliega Dan; card aparte si se quiere.
- El conciliador de 2.4 (ticket `2026-12-07-maquetas-conciliador-2-4`), que comparte la lectura del estado de cuenta.
