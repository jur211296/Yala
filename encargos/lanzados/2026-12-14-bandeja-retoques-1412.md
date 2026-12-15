Yala
# Retoques de la Bandeja: aviso «te pagó» con su tipo, chip «Avisos» en el iPhone SE, gastos de ejemplo y Apple Pay en pausa
card: YAL-434
toca: Yala/Services/Groups/GroupNotificationService.swift, Yala/App/Logic/Avisos24/TipoAviso24.swift, Yala/App/Views/Inbox/Avisos24/Avisos24ChipLista.swift, Yala/Seed/DevSeedDrafts.swift, Yala/App/Intents/QuickExpenseIntent.swift, Yala/App/Services/ApplePayDraftService.swift, YalaTests/BandejaRetoques1412/, tickets/backlog/2026-12-14-chip-avisos-fuera-de-pantalla-en-se.md, tickets/backlog/2026-12-08-apple-pay-en-pausa-el-aviso-dice-por-revisar.md, tickets/done/2026-12-14-chip-avisos-fuera-de-pantalla-en-se.md, tickets/done/2026-12-08-apple-pay-en-pausa-el-aviso-dice-por-revisar.md, tickets/done/2026-12-14-bandeja-retoques.md
cierre: cierra-sola
esfuerzo: medium

Jürgen autorizó encolarlo el 14-dic (16:14 Lima). Lote de cinco tareas chicas de la Bandeja, un PR y un cierre.

## Qué se pide
1. YAL-434 · Cuando alguien te paga en un grupo, el aviso local «X te pagó S/ N» (GroupNotificationService, liquidación) sale sin tipo y la Bandeja lo guarda como actividad gris «Para tu registro». Debe salir con TipoAviso24.grupoTePagaron, como ya hace el recordatorio de deuda saldada (el arreglo hermano de YAL-432 cubrió solo los que piden algo).
2. YAL-436 · En el iPhone SE con texto grande y «De tu IA» encendido, el chip «Avisos» queda entero fuera de la pantalla (empieza en x=382 de 375 pt) con su número de sin leer. Recomendado: que al abrir la Bandeja con avisos sin leer la fila se desplace para que «Avisos» se vea, o que los chips se compacten; elige lo más robusto y muéstralo en el artifact. Si el archivo de la fila de chips no está en el toca, amplíalo con ese archivo. Ticket tickets/backlog/2026-12-14-chip-avisos-fuera-de-pantalla-en-se.md.
3. YAL-437 · Dos pruebas del chip «Avisos» fallan en el iPhone SE porque cuentan filas visibles con filas(app).count: contar por identificador con desplazamiento (o comprobar las cinco filas por su id). Amplía el toca con el archivo de esas pruebas.
4. YAL-105 · En los gastos de ejemplo de la Bandeja (Yala/Seed/DevSeedDrafts.swift), el comentario dice «no localizadas» y sí lo están: corregir el comentario.
5. YAL-56 · Con Apple Pay en pausa en Integraciones, el pago no llega a la Bandeja pero la acción de Atajos igual manda «Pago de S/ … por revisar». Con la pausa, el aviso no debe salir (o debe decir lo que de verdad pasó). Ticket tickets/backlog/2026-12-08-apple-pay-en-pausa-el-aviso-dice-por-revisar.md.
En paralelo corre «Bandeja: el mismo gasto compartido entra dos veces» (InboxArrivalJoin, InboxMatchLogic, GroupBridge…): no toques esos archivos.

## Cómo se sabe que está bien
- El aviso «te pagó» llega a la Bandeja con su tipo y no en gris; prueba que lo cubre.
- En el SE con texto grande se ve el chip «Avisos»; las dos pruebas pasan en el SE.
- Con Apple Pay en pausa no sale «por revisar»; prueba que lo cubre.
- Nota de cierre en tickets/done/2026-12-14-bandeja-retoques.md.

## Qué NO hay que tocar
- Datos reales de Jürgen. Nada en el esquema de iCloud de producción; si hiciera falta un cambio de esquema, solo Development y se anota en el cierre.
- Simuladores solo con Debug-Dev. En el iPhone 14 de QA no se instala nada encima de la Yala de TestFlight: solo Debug-Dev. Nunca el iPhone personal de Jürgen. Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. En el iPhone 14: no modificar datos existentes, datos de prueba solo como «PRUEBA-…» y borrados antes de cerrar, nada en grupos reales.
- Nada fuera del toca. Si la causa vive en un archivo fuera, amplía el toca solo con ese archivo y anótalo en el cierre; si crece a más de unos 15 archivos, cierra lo estable con PR parcial y deja un encargo de continuación.
- Si aparece una decisión de diseño visible para el usuario que no está tomada, no la inventes: deja la propuesta con la recomendada marcada en el artifact y sigue con lo demás.

## Pruebas y dispositivos
- Compilar UNA vez con `xcodebuild -jobs 2` y correr los tests filtrados sin recompilar. Las pruebas nuevas van en la subcarpeta de tests del toca.
- Permiso explícito para un segundo simulador o el iPhone 14 de QA por DeviceMCP, solo Debug-Dev. Si el iPhone 14 está ocupado, sigue con simulador.
- Al cerrar: apaga y borra los simuladores usados, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.

## Entrega
- Artifact visual de Claude con cada caso: qué vivía el usuario, la causa en lenguaje de usuario, y el antes y después (captura o prueba). Nunca Markdown ni PDF como entregable.
- Cada card que cubre el lote queda cerrada o movida con motivo; los tickets de backlog del toca pasan a done con su nota.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides y lo anotas; lo que solo Jürgen puede decidir queda en el artifact con la recomendada marcada. Siempre la opción más robusta aunque tome más tiempo.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge de otro PR.
- Todo ticket nuevo lleva su card creada o enlazada.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, bypass)

1. **YAL-434, dónde se arregla:** en `GroupNoticeTypeLogic` del PR de YAL-432 (aún abierto), mergeando su rama en esta. `.settlement → .grupoTePagaron`, el tipo que ya usa el recordatorio de deuda saldada. Sin tocar `TipoAviso24`.
2. **YAL-436, desplazar o compactar:** desplazar la fila lo mínimo (`scrollTo(anchor: nil)`) para que «Avisos» se vea cuando hay sin leer, al abrir y al subir el número; no si ya está elegido. Compactar cambia el diseño: queda como propuesta en el artifact. El toca se amplía con `InboxView.swift`, donde vive la fila.
3. **YAL-437:** contar por identificador bajando la lista; volver arriba cambiando de chip (un arrastre de más cierra la hoja). Toca ampliado con `Avisos24UITests.swift`.
4. **YAL-105:** solo el comentario.
5. **YAL-56, con pausa:** silencio total (ni aviso, ni tarjeta, ni registro). Sin pausa y sin encolar: aviso de error del atajo. Sin texto nuevo.
6. **Toca ampliado también con `AvisosDeGrupoConTipoTests.swift`**, que fijaba la liquidación como actividad.
7. **Decisión pendiente de la vuelta a iCloud:** no es de este lote; se dice en el cierre.
