---
id: 2026-12-07-maquetas-integraciones-2-4
status: backlog
priority: high
area: settings
created: 2026-12-07
updated: 2026-12-08
source: Pedido de Jürgen (7-dic-2026, t2312u y t2313u) y su segunda ronda (8-dic). Diseño en docs/propuestas/integraciones-2-4/ronda-2/. Card tablero-integraciones-2-4-construir-la-pagina-y-m77n
---
# Integraciones: una sola página en Preferencias, con chips, detalle por integración y guías de pasos exactos (2.4)

**Elegido el 8-dic (t2318u): las 16 recomendadas.** Se construye en tres partes: la **parte 1** (la página, el detalle
por integración, el «?» y los interruptores) está hecha: `tickets/done/2026-12-08-integraciones-2-4-parte-1.md`. La **parte 2**
(las guías de pasos exactos, «Banco» → «App» en Atajos, los nombres de iOS) también:
`tickets/done/2026-12-08-integraciones-2-4-parte-2.md`. Queda la parte 3 (leer recibos de comercios en el servidor). Este ticket describe la **segunda ronda**, que sustituye a la primera. Las
maquetas están en el artifact https://claude.ai/artifact/EPcmRBsPrHUSnnjgbMfZZq (fuente:
`docs/propuestas/integraciones-2-4/ronda-2/index.html`). La ronda 1 sigue en
https://claude.ai/artifact/XR7b6YebrMuEVeZXCk6x9Y para comparar, y ya no manda.

La elección se guarda en la base de la ronda 2, colección `decisiones`: un documento por tema (`navegacion`,
`interruptor`, `ayuda`, `nombres`, `chips`, `app_o_banco`, `pantalla`, `guarda`, `palabras`, `facilidades`,
`correos_cualquiera`, `filtros`, `web_siri`, `web_nombres`, `qr`, `accion`), cada uno con `opcion` y `nota`. Lo de abajo
es la **recomendación**; si Jürgen elige otra cosa, se reescriben las secciones afectadas antes de encolarlo.

## Qué cambia para la persona

- En Ajustes › Preferencias, la última fila es **Integraciones**. Dentro, dos grupos: **Se anotan solos** (Avisos
  de apps, Apple Pay, Correos) y **Asistentes** (Siri, Claude, ChatGPT, Grok).
- **Sin interruptores en la lista.** Cada fila lleva ícono, nombre, un chip de estado y una flecha: «Sin conectar»,
  «2 apps», «Conectado», «Leyendo 3 correos», «En pausa», «Revisar», «Vuelve a conectar», «Necesita tu cuenta»,
  «Listo» (Siri).
- Bajo el primer grupo, el candado: «Yala solo lee lo que le llega. No puede pagar ni mover tu dinero.»
- El «?» de arriba abre **una hoja con una sección por integración**: qué hace cada una, en dos o tres frases.
- La fila abre **siempre su detalle**. Sin conectar, el detalle dice qué hace falta y cuánto tarda, con
  «Empezar» (o «Seguir donde quedaste»). Conectada, el detalle trae el estado, **el interruptor dentro**, «Ver los pasos
  otra vez» y la guía de la web. En Avisos (por app) y Apple Pay el interruptor pausa; en las IA, apagarlo
  desconecta, con confirmación. Correos no lleva interruptor: se deja de reenviar borrando el filtro.
- **Avisos de apps** (antes «Avisos del banco»): se elige la **app** que avisa (Yape, el banco u «Otra app»), no el
  banco. En el detalle, una fila por app con su interruptor, la cuenta de cada app y «Añadir otra app».
- **Correos** (antes «Correo del banco»): de **cualquier remitente** (banco, Rappi, Uber…), un filtro de Gmail por
  remitente.
- Todas las guías: un paso por pantalla con dibujo sin texto; arriba «Salir», el nombre, «x de n» y unas rayitas
  que llevan a un paso ya visto; cada paso dice **en qué app se hace** y el nombre exacto de lo que se toca;
  abajo, siempre, «‹ Atrás» y «Siguiente ›». Un botón por paso hace lo que Yala puede dejar listo (abrir la app,
  copiar). El último paso espera el primer gasto y lo celebra con confeti y el gasto ya en la Bandeja.
- **«¿Tienes problemas?»** en cada paso y en el detalle (sustituye a «Me trabé»): abre la guía de la web
  (`https://yala-app.pe/guias/<guía>/`), su PDF y «Escribirle a Yala». Siri lleva a `https://yala-app.pe/guias/`.
- Textos revisados contra `docs/planning/BRAND-VOICE.md`; la tabla, en la sección «Textos» del artifact.

## Pasos exactos (iOS 27, español de Latinoamérica)

Están en la sección «Pasos exactos» del artifact, cada uno con su fuente y si se vio en un iPhone. Resumen de
Avisos de apps: elegir la app · Ajustes › Notificaciones › Yape › «Previsualización» › «Siempre» · Atajos, «+» ·
pestaña «Automatización» › «Apps» › «Notificación» · «App» › Yape, sin filtros · buscar «Yala» › «Registrar
movimiento desde texto» · «Texto» › «Seleccionar variable» › «Notificación» · la flecha › y «Banco» › Yape, «‹» para
guardar · esperar el primer gasto. **Sin verificar en un iPhone, y hay que medirlo antes de grabar la guía:** los
pasos de Apple Pay desde «Cartera» y los menús de Claude, ChatGPT y Grok.

## Qué se toca

- `Yala/App/Views/Profile/ProfileView.swift`: quitar las filas de Siri y Atajos, Avisos del banco, Correo del
  banco y «Tu IA»; añadir Integraciones al final de Preferencias (fuera en solo grupos, como hoy).
- Vista nueva `Views/Settings/Integraciones/` (página, detalle, hoja «?», hoja «¿Tienes problemas?») y lógica pura
  de estados y chips en `Logic/Integraciones/`, sobre lo que ya existe: `BankNoticeActivityStore` +
  `BankNoticeStatus`, borradores `applePay` / `siri` / `aiConnector`, `BankEmailAddressInfo.lastReceivedAtMs`,
  `ConectaTuIAClient.connections()`.
- Avisos de apps: la elección del primer paso sigue alimentando `BankNoticeIntent` (estado, pausa y cuenta por app;
  ver «Lo verificado» del artifact). «Otra app» va sin reglas propias.
- Pausa de Apple Pay: marca en el App Group que la acción lee antes de encolar (`ApplePayPendingStore`).
- Componente de guía nuevo sobre `YalaStepGuide` (mismo `StepGuideProgressStore`) con Atrás/Siguiente, saltar a un
  paso visto y la etiqueta de la app. Las entradas de hoy (Tutoriales, Bandeja, Primeros pasos,
  `BankNoticeBankView`) abren las guías nuevas.
- Facilidades nuevas y pequeñas: «Copiar «Yala»» para el buscador de Atajos y «Mandarme el enlace» (hoja de
  compartir) en el paso de Gmail.
- El código QR que pediste, si Jürgen elige la recomendada: en cada guía de la web, un QR que abre en el iPhone esa
  guía de Yala en el mismo paso. Pide un enlace propio de Yala a cada guía y un cambio en `Web/`, aparte.
- Textos nuevos en los 16 idiomas.
- **Corregir dos nombres de iOS** en la app y en la web: «Mostrar vista previa» → «Previsualización» y «Wallet» →
  «Cartera» (vistos en iOS 27.2.1 el 8-dic). La web (`Web/`) va en su propio cambio.

## Lo que pide al servidor (aparte, lo despliega Dan)

1. **Lectura de recibos**: ajustar las instrucciones de `gateway/src/mail/read.ts` (hoy hablan de bancos y
   billeteras) para recibos de comercios (Rappi, Uber) y probarlas con correos reales.
2. **Remitentes para el chip de Correos**: guardar quién mandó cada correo leído. Sin esto, el chip se aproxima en
   el iPhone con los gastos que llegaron.
3. **Pausa de Correos y de las IA** sin desconectar: solo si Jürgen elige «En todas, con servidor». Con la
   recomendada, Correos se deja de reenviar borrando el filtro y las IA se desconectan.

## Criterios de aceptación

1. Preferencias termina en «Integraciones»; las cuatro filas viejas ya no están en Ajustes.
2. La lista no tiene interruptores: cada fila lleva chip y flecha, y cada chip sale de un dato real.
3. La fila abre su detalle; el interruptor vive dentro: pausa en Avisos (por app) y Apple Pay, y en las IA
   desconecta con confirmación.
4. El «?» explica cada integración por separado.
5. Avisos de apps pide la app, no el banco; con una app sin reglas, lo que llega queda en la Bandeja para completar.
6. Sin cuenta de Yala, Correos y las IA se ven con «Necesita tu cuenta» y explican por qué.
7. Todas las guías usan el mismo componente: Atrás y Siguiente siempre abajo, rayitas que saltan a un paso visto,
   «Salir» guarda el avance, la app de cada paso a la vista, «¿Tienes problemas?» lleva a la guía de la web.
8. El último paso espera el primer gasto de esa fuente y lo celebra con el gasto ya en la Bandeja.
9. Ningún texto usa «movimiento» para lo que se anota, ni «Me trabé».
10. Claro y oscuro, Dynamic Type hasta AX5 y VoiceOver en la página, el detalle y las guías.

## Pruebas previstas

- Unit: chips por fuente y escenario (tabla de casos); pausa de Apple Pay en la acción; elección de app →
  `BankNoticeIntent` (estado, pausa y cuenta por app).
- XCUITest: Preferencias → Integraciones → detalle; «Empezar» abre la guía; Atrás/Siguiente y saltar a un paso
  visto; «Salir» y «Seguir donde quedaste»; pausar y reanudar una app de Avisos; recorrer una guía hasta el paso que
  escucha con un aviso de ejemplo sembrado (`-uitest-*`).
- Servidor: un recibo real de Rappi y otro de Uber reenviados a una dirección de staging llegan como gasto; el mismo
  pedido por correo de Rappi y por aviso de la tarjeta, ¿se juntan o salen dos?
- Device-QA en el iPhone 14 (Yala Dev): medir los pasos de Apple Pay desde «Cartera» antes de grabar la guía; una
  automatización real de Avisos que llegue con el teléfono bloqueado y la celebración al volver.
