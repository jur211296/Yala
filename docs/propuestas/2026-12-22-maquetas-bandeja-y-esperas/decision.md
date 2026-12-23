# Decisión: Bandeja vacía y mascota en las esperas

Jürgen, 22-dic-2026, sobre el [lienzo](https://claude.ai/artifact/SsM6WRBhx1nVceUkdfYhGt). Copia local: `index.html`.

## Elegidas

**A1 · Todo cae en la alcancía**, para la Bandeja vacía (`BandejaVaciaConMascota.swift`).
- La Gota centrada (160 pt en la maqueta) y seis fichas de 48 pt en arco: voz, fotos, correo, Apple Pay, Siri y pagos planificados. Cada una cae por la ranura y la Gota da un saltito al final.
- La animación pasa una vez al abrir. En la maqueta se repite cada 8 s solo para verla.
- Texto: «Sin borradores pendientes» y «Aquí llega lo que apunté por ti: voz, fotos, correo, Apple Pay, Siri y pagos planificados.» La cadena es `mascotaBandeja.pestanas.bandeja.vacio`, en los 16 idiomas.
- La tarjeta «Apunta desde tu IA» sigue debajo, con sus mismas condiciones.

**B1 · Trabaja contigo**, para «Conciliar con tu banco» (`ConciliadorLecturaView.swift`).
- La Gota grande arriba, título y cuenta centrados, y la tarjeta de pasos con el activo en negrita y un detalle debajo.
- Un gesto por paso, todos ya dibujados: `pensando`, `propone`, `cuentaSinTomarPartido`, `ayuda` y `loHizo`.
- «Los pasos actuales están bien»: quedan los cuatro pasos de la maqueta.

En las dos: con la mascota apagada, la pantalla de hoy; con «Reducir movimiento», la Gota quieta. La Gota grande va con
`.mascotaContexto(.bienvenida)`, y 160 pt es un lado nuevo (hoy el mayor es `MascotaLado.grande`, 96).

## Guardada para más adelante

**A3 · Descansa en su bandeja.** Le gustó mucho, para otras secciones. Falta decidir cuáles. La cara `dormido` ya existe en
`MascotaCara`; habría que dibujar las «z» y el sitio donde descansa.

## Segunda vuelta (22-dic-2026)

- **Duración mínima en B1:** 0,8 s en cada uno de los tres últimos pasos (2,4 s como mucho). Comparar es casi instantáneo
  (`ConciliadorModelo.leer` pasa de 2 a 4 seguido) y sin eso los gestos no se ven.
- **Van fijas primero:** «Conciliar con tu banco» (B1) y «Empieza con tu último mes» (U1 en el lienzo,
  `Importar24PasoLeer`). En la segunda, los tres pasos se ven desde el principio.
- **Las otras seis, aprobadas** el mismo día («están geniales todas»), con sus dos textos nuevos (página «C · Las otras esperas», hoy y propuesta lado a lado):

| En el lienzo | Pantalla | Propuesta | Estado |
|---|---|---|---|
| C1 | Restaurar desde iCloud (`RestoreProgressView`) | Gota grande y cifras con nombre. Texto nuevo al final: «¡Tus datos volvieron!» | Aprobada |
| C2 | Cambiar la divisa (`CambioDeDivisaPantalla`) | Gota sentada en la tarjeta; el resto queda igual | Aprobada |
| C3 | Activar la nube o volver a iCloud (`CloudProgressStepsView`) | Gota chica que baja de paso en paso (B2) | Aprobada |
| C4 | Foto, foto en grupo y boleta (`ImageSelectionView`, `GroupPhotoCaptureView`, `DividirBoletaReadingStep`) | Gota asomada a la foto, sin ruedita | Aprobada |
| C5 | Buscar el aviso del banco (`BuscandoAvisoBancoView`) | A3 compacta con los registros debajo (ver la tercera vuelta) | Aprobada, compacta |
| C6 | Abrir una invitación (`WelcomeInviteOpeningView`) | Gota con el sobre en lugar de la ruedita; el logo se queda | Aprobada |

Sin mascota: cerrar sesión, borrar datos o la cuenta, exportar y los botones que cargan.

## Tercera vuelta (22-dic-2026): aprobada

Jürgen eligió la **compacta** en C5 y aprobó D1, D2 y D3.

- **C5 cambia por pedido de Jürgen:** A3 aparece mientras busca el movimiento, con los registros debajo. Dos tamaños:
  compacta (recomendada, dentro de la tarjeta del aviso) y grande. Al llegar, la Gota despierta y la fila entra primera; si no
  llega, queda despierta con «Reintentar». Mientras se ve, no sale la Gota que explica la Bandeja (`explanatoryText` de
  `InboxView`): nunca dos a la vez. Textos nuevos: «¡Llegó!», «Revísalo y guárdalo.» y «Todavía no llega».
- **D1 · Registro por voz** (`VoiceRecordingView`): la Gota grande escucha, piensa y trae el papel; sustituye a la de 28 pt y
  al círculo del micrófono. Vale igual en Primeros pasos, con la franja de cortesía.
- **D2 · Foto de práctica** (`RecordTutorialView` → `ImageSelectionView`): la pieza de C4 con la franja.
- **D3 · Entrar a tu cuenta** (`WelcomePrivateICloudGateView`, `WelcomeGroupsGateView`, `WelcomeCloudSignInView`): una pieza
  para revisar, comprobar, verificar, crear y conectar. También para `FullModeActivationFinaleView` («Activando tu cuenta…»).
- **Sin cambio:** la práctica con Yala IA y el primer registro ya llevan la Gota. **Sin mascota:** «Preparando tu dirección…»
  y las esperas de borrado.

## Cuarta vuelta (22-dic-2026): los asistentes con preguntas, aprobada

Jürgen eligió **«La Gota pregunta»** (al lado, con su globo) y la quiere en los tres marcos a la vez.

Hoy hay tres marcos para lo mismo. Vigentes en `origin/2.4`: `WelcomeConversationView` (la bienvenida; el `OnboardingView` de
siete pasos es el viejo y solo queda en `FullModeActivationView.legacyOnboarding`), `TutorialQuestionScreen` (Primeros pasos;
`FirstAccountFlowView` lleva su copia de la cabecera) y `AsistenteCreacionView` (cuenta, presupuesto, pago, préstamo, grupo, favorito).

- **Una forma para los tres:** la Gota (72 pt) hace la pregunta en su globo, tramos y «2 de 4» arriba, la tarjeta de lo que
  se crea siempre a la vista y una sola fila de opción. Al final la Gota celebra (`loHizo`); en el resumen, `propone`.
- **No cambia:** preguntas, orden, textos, qué avanza solo y qué pide «Siguiente», «Usar formulario», los valores sugeridos.
- **Descartada:** la Gota de 116 pt arriba.
- La tarjeta de «Nuevo presupuesto» ya existe: `FirstBudgetCardPreview`. Las de pago y cuenta también; faltarían grupo y favorito.
- 72 pt pasa del tope de 64 en uso (`MascotaReglas.topeEnUso`): decidir si va con `.bienvenida` o se queda en 64.

## Quinta vuelta (22-dic-2026): dentro del chat, aprobada

`ChatGuidedFlowCard`, `ChatGuidedCreateFlowCard` y `ChatGuidedGroupFlowCard` (presupuesto, pago, cuenta, categoría, favorito, grupo,
deuda de antes y gasto de grupo).

- La misma forma, sin la caja con borde: tarjeta de lo que se crea con sus tramos, la Gota que pregunta y las opciones a todo el ancho.
- La frase de entrada («Armemos tu presupuesto…») pasa al globo de la primera pregunta: así hay una Gota, no la firma y otra más.
- Al crear, la Gota celebra (`loHizo`) en lugar del ✓. «Ahora no», «Cambiar», «Lo dijiste tú» y los textos no cambian.

## Orden de construcción, aprobado por Jürgen el 22-dic-2026

En sesiones aparte:

1. La Bandeja vacía (A1), «Conciliar con tu banco» (B1) y «Empieza con tu último mes» (U1).
2. Los asistentes (E1 a E4): una pieza común para bienvenida, Primeros pasos, «Nuevo…» y chat.
3. Voz (D1), foto (C4 y D2) y aviso del banco (C5, compacta).
4. Entrar a tu cuenta (D3), iCloud (C1), nube (C3), divisa (C2) e invitación (C6).
