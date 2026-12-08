---
id: 2026-12-07-maquetas-integraciones-2-4
status: backlog
priority: high
area: settings
created: 2026-12-07
updated: 2026-12-07
source: Pedido de Jürgen (7-dic-2026, t2312u y t2313u). Diseño en docs/propuestas/integraciones-2-4/. Card tablero-integraciones-2-4-construir-la-pagina-y-m77n
---
# Integraciones: una sola página en Preferencias y guías de conexión con un solo patrón (2.4)

**Espera la elección de Jürgen.** Las maquetas están en el artifact
https://claude.ai/artifact/XR7b6YebrMuEVeZXCk6x9Y (fuente: `docs/propuestas/integraciones-2-4/index.html`). La
elección se guarda en su base, colección `decisiones` (`propuesta`, `orden`, `interruptor`, `guia`, `celebra`,
`ayuda`; cada documento con `opcion` y `nota`). Este ticket describe la **recomendación A1**; si Jürgen elige otra
cosa, se reescriben las secciones afectadas antes de encolarlo.

## Qué cambia para la persona

- En Ajustes › Preferencias, la última fila es **Integraciones**. Dentro, dos grupos: **Movimientos automáticos**
  (Avisos del banco, Apple Pay, Correo del banco) y **Asistentes** (Siri y Atajos, Claude, ChatGPT, Grok). Cada
  fila lleva ícono, una línea de estado real y un interruptor (Siri no lleva interruptor).
- Bajo los movimientos, la nota del candado: «Yala recibe tus movimientos. No puede pagar, transferir ni mover
  dinero de tus cuentas».
- Arriba a la derecha, un «?» con una hoja corta de tres dibujos: cómo llega un movimiento, qué ve Yala, qué no
  puede hacer.
- El interruptor, la primera vez, abre la guía. Ya conectado, pausa y reanuda sin borrar nada en Atajos ni en el
  correo. En una IA, apagar desconecta (con confirmación).
- Las cinco guías comparten un esqueleto: un paso por pantalla con dibujo, barra de avance, un botón que hace el
  paso, «Me trabé», y un último paso que escucha y celebra el primer movimiento con confeti y la fila ya en la
  Bandeja.

## Qué se toca

- `Yala/App/Views/Profile/ProfileView.swift`: quitar las filas de Siri y Atajos, Avisos del banco, Correo del
  banco y «Tu IA»; añadir la fila Integraciones al final de Preferencias (fuera en solo grupos, como hoy).
- Vista nueva `Views/Settings/Integraciones/` y lógica pura de estados en `Logic/Integraciones/`, que lee lo que
  ya existe: `BankNoticeActivityStore` + `BankNoticeStatus` (avisos), borradores `applePay` / `siri` /
  `aiConnector` (como `ApplePayAutomationGuideView` y `ConectaTuIAView`), `BankEmailAddressInfo.lastReceivedAtMs`
  (correo) y `ConectaTuIAClient.connections()` (IA).
- Pausa de Apple Pay: marca en el App Group que la acción de Atajos lee antes de encolar (`ApplePayPendingStore`).
- Pausa de avisos desde la página: pone `BankNoticeSettings.isPaused` en todos los bancos conocidos.
- Componente de guía nuevo sobre `YalaStepGuide` (mismo guardado de avance, `StepGuideProgressStore`) con dibujos
  en SwiftUI sin texto incrustado; las cinco guías lo usan. Las entradas de hoy (Tutoriales, Bandeja, paso 7 de
  Primeros pasos, `BankNoticeBankView`) abren las guías nuevas.
- Textos nuevos en los 16 idiomas.
- **Servidor (aparte, lo despliega Dan):** pausa del Correo en el gateway (dejar de leer esa dirección mientras
  está en pausa) y, si se quiere «usado hoy» real en las IA, que el conector guarde el último uso por conexión.
  Sin eso, el Correo sale sin interruptor de pausa y las IA muestran su último apunte.

## Criterios de aceptación

1. Preferencias termina en «Integraciones»; las cuatro filas viejas ya no están en Ajustes.
2. Cada estado sale de un dato real: avisos (esperando, funcionando con el último, silencio, pausa), Apple Pay
   (último pago o «nunca llegó nada»), correo (último correo o «aún no llegó ninguno»), IA (conectada desde,
   último apunte, sesión vencida), Siri (listo; «Pro o modelo del iPhone» sin Pro).
3. Sin cuenta de Yala, Correo y las IA se ven con «Necesita tu cuenta de Yala» en vez de desaparecer.
4. Pausar Avisos o Apple Pay hace que lo que llega se ignore y no se guarde; reanudar vuelve a aceptarlo.
5. Apagar una IA pide confirmación y desconecta.
6. Las cinco guías usan el mismo componente: avance arriba, un paso por pantalla, «Salir» guarda el avance, «Me
   trabé» abre el formulario de ayuda.
7. El último paso espera el primer movimiento de esa fuente y, al llegar, lo celebra con la fila ya en la Bandeja.
8. Claro y oscuro, Dynamic Type hasta AX5 y VoiceOver en la página y en las guías.

## Pruebas previstas

- Unit: lógica de estado por fuente (tabla de casos), pausa de Apple Pay en la acción, pausa global de avisos.
- XCUITest: Preferencias → Integraciones; interruptor sin conectar abre la guía; pausar y reanudar Apple Pay;
  recorrer una guía hasta el paso que escucha con un aviso de ejemplo sembrado (`-uitest-*`).
- Device-QA en el iPhone 14: una automatización real de Atajos (Yala Dev) que llegue con el teléfono bloqueado y la
  celebración al volver.
