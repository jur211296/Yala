Yala
# iOS 2.4: etiqueta propia «Yala web» en la Bandeja del iPhone para lo apuntado desde la web
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-31
pruebas-pesadas: si
toca: Yala/Models/DraftSourceType.swift, Yala/Models/InboxDraft.swift, Yala/App/Logic/InboxDraftSourceName.swift, Yala/App/Logic/InboxMatchLogic.swift, Yala/App/Logic/RecurringFromRecord/RecurringFromRecordLogic.swift, Yala/App/Models/SessionState.swift, Yala/App/Views/Inbox/InboxDraftRowView.swift, Yala/App/Views/Inbox/InboxView.swift, Yala/Utils/L10n.swift, YalaTests/BandejaOrigenYalaWeb20261221, capturas/2026-12-21-tanda-ios-bandeja-yala-web
release: no

## Contexto
Card **YAL-31** (2.4): hoy lo apuntado en Yala web entra en la Bandeja del iPhone como «Automatización» con la evidencia «Yala web». La maqueta aprobada promete mostrar la etiqueta propia «Yala web».
Para diseñar el badge/etiqueta e ícono de origen en la fila de Bandeja, usa **Mobbin** como referencia si hace falta afinar contraste o jerarquía visual, respetando los tokens de Yala.

Rama base: 2.4. No esperar CI ni merge de ningún otro PR.

## Qué hay que hacer
1. Añadir el caso propio de Yala web en DraftSourceType (Yala/Models/DraftSourceType.swift), manteniendo retrocompatibilidad con registros/borradores existentes que ya llegaron con origen .automation y evidencia «Yala web».
2. Actualizar los switch exhaustivos y vistas de Bandeja (InboxDraft.swift, InboxDraftSourceName.swift, InboxMatchLogic.swift, RecurringFromRecordLogic.swift, SessionState.swift, InboxDraftRowView.swift, InboxView.swift).
3. Añadir la clave localizada «Yala web» en Yala/Utils/L10n.swift y en los catálogos de idiomas correspondientes (los 16 idiomas soportados por Yala).
4. Añadir pruebas unitarias en YalaTests/BandejaOrigenYalaWeb20261221/ cubriendo decodificación, compatibilidad, nombre/ícono de origen y filtrado en Bandeja.
5. Si es viable en simulador, guardar captura de la etiqueta en capturas/2026-12-21-tanda-ios-bandeja-yala-web/.

## Reglas de compilación, simuladores y limpieza
- Permiso explícito para hasta **2 simuladores en la Max o 1 en la Mini**, o el **iPhone 14 de QA por DeviceMCP** (sin reintentar en bucle si sale ocupado).
- Compilar una sola vez y correr pruebas filtradas sin recompilar.
- Al lanzar y al cerrar, borrar sin preguntar el DerivedData de este worktree y las cachés de XcodeBuildMCP de worktrees retirados/mergeados; apagar y limpiar los simuladores abiertos por esta sesión.

## Qué NO hay que tocar
- No tocar webapp/, gateway/, flujo de caja, Boleta, Conciliador ni TipoAviso24.

## Cómo se sabe que está bien
- Compila limpio en Swift sin warnings en switches de DraftSourceType, pruebas nuevas y existentes de Bandeja en verde.
- Commits y PR sin firma de IA.
- Abrir PR hacia 2.4 y dejarlo en auto-merge apenas queda abierto con el CI en marcha (sin esperar CI ni merge).
- Terminar con /cerrar-total.
