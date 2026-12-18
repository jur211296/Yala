Yala
# Bandeja: ícono real de subcategoría, tarjetas de Avisos y botón de deslizar
---
toca: Yala/App/Views/Groups/GroupExpenseFormView.swift, Yala/App/Views/Inbox/InboxDraftEditSheet.swift, Yala/App/Views/Inbox/GroupExpenseAccountAndSubcategoryFinalizationSheet.swift, Yala/App/Views/Inbox/GroupExpenseDraftFinalizationSheet.swift, Yala/App/Views/Transactions/NewTransactionView.swift, Yala/App/Views/Voice/VoiceDraftReviewCard.swift, Yala/App/Views/Favorites/FavoriteEditorView.swift, Yala/Models/Subcategory.swift, Yala/App/Views/Inbox/Avisos24/Avisos24ChipLista.swift, Yala/App/Views/Inbox/Avisos24/Avisos24Apariencia.swift, Yala/App/Views/Inbox/Avisos24/Avisos24InboxSection.swift, Yala/App/Views/Inbox/InboxView.swift, YalaTests/BandejaPulidoIconoAvisos/
cierre: cierra-sola
esfuerzo: medium
card: YAL-593
escrito: 2026-12-17
pruebas-ui: si
---

Fecha: 2026-12-17

Escrito: 2026-12-17 18:47 Lima, en el chat de Frank. Si lees esto más de 7 días después, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Lote chico de pulido de Bandeja de Entrada en rama 2.4 autorizado por Jürgen el 17-dic en el chat de Frank (decisión t2464u, recibo \`01MA36CT7JCZVDNJZP2KQQDY0T\`). Agrupa tres arreglos acotados y relacionados:

Cards en Linear (cierra las tres con el mismo PR):
- **YAL-591** (Media, v2.4): Bandeja y formularios — mostrar el ícono real de la subcategoría en la píldora de edición. https://linear.app/yala-pe/issue/YAL-591
- **YAL-592** (Media, v2.4): Bandeja · Avisos — alinear las filas como tarjetas individuales coherentes con Pendientes y Archivados. https://linear.app/yala-pe/issue/YAL-592
- **YAL-593** (Alta, v2.4): Bandeja · Avisos — corregir el botón blanco vacío al deslizar para descartar (y tinte al aprobar en Pendientes). https://linear.app/yala-pe/issue/YAL-593

## Contexto
Jürgen reportó el 17-dic tres problemas visibles en Bandeja de Entrada (rama 2.4):
1. En «Nuevo gasto» de grupo (y en el resto de hojas de edición que usan \`SelectionChip\` para subcategoría), la píldora muestra un ícono fijo genérico de etiqueta (\`"tag"\`) en lugar del ícono real de la subcategoría elegida (o el de su categoría padre). En la lista de filas de Bandeja sí se muestra bien.
2. En la pestaña **Avisos**, las filas se ven bajas, pegadas en un bloque plano, con ícono cuadrado chico y encabezados en mayúsculas («AYER», «ESTA SEMANA»), lo que rompe la coherencia visual frente a las tarjetas individuales de Pendientes y Archivados.
3. Al deslizar un aviso en modo oscuro para descartarlo, aparece una píldora blanca vacía sin ícono ni texto legibles porque la acción \`.trailing\` no tiene \`.tint(...)\` explícito y hereda el blanco de la Bandeja. La acción \`.leading\` de aprobar borrador en Pendientes tiene el mismo descuido.

## Qué se pide

### 1. Ícono real de subcategoría en las píldoras de edición (YAL-591)
- Añadir un helper compartido en \`Yala/Models/Subcategory.swift\` (por ejemplo \`effectiveIconName\`) que resuelva:
  1. \`iconName\` propio de la subcategoría (si existe y no está vacío),
  2. si no, \`safeCategory.iconName\` (el de su categoría padre, si existe y no está vacío),
  3. y solo como último recurso \`"tag"\`.
- Reemplazar \`icon: "tag"\` fijo en \`SelectionChip\` de estas 7 vistas por la resolución con ese helper (\`selectedSubcategory?.effectiveIconName ?? "tag"\`):
  - \`Yala/App/Views/Groups/GroupExpenseFormView.swift\`
  - \`Yala/App/Views/Inbox/InboxDraftEditSheet.swift\`
  - \`Yala/App/Views/Inbox/GroupExpenseAccountAndSubcategoryFinalizationSheet.swift\`
  - \`Yala/App/Views/Inbox/GroupExpenseDraftFinalizationSheet.swift\`
  - \`Yala/App/Views/Transactions/NewTransactionView.swift\`
  - \`Yala/App/Views/Voice/VoiceDraftReviewCard.swift\`
  - \`Yala/App/Views/Favorites/FavoriteEditorView.swift\`
- Verificar que el color/tinte y la legibilidad del ícono en la píldora sigan funcionando bien en modo claro y oscuro.

### 2. Tarjetas individuales en Avisos alineadas con Pendientes y Archivados (YAL-592)
- En \`Avisos24ChipLista.swift\`, \`Avisos24Apariencia.swift\` y \`Avisos24InboxSection.swift\`:
  - Pasar cada aviso a **tarjeta individual** alineada con el molde de Pendientes y Archivados: \`DS.ListRow\` (\`paddingV: 12\`, \`paddingH: 14\`), radio \`DS.Radius.card\`, fondo \`.thCard\` con tinte suave \`theme.accent.opacity(0.06)\` en avisos no leídos, sombra \`radius: 6, y: 3\`, y separación vertical entre tarjetas igual a Pendientes/Archivados tanto en \`Avisos24ChipLista\` como en \`Avisos24PorVencerBloque\`.
  - Ícono circular de \`40pt\` (\`DS.ListRow.iconSize\`) con ícono \`DS.Typography.label\`.
  - Título en \`DS.Typography.label\` y hasta 2 líneas en el cuerpo (\`DS.Typography.caption\`).
  - Cápsula discreta de tipo/nivel con el mismo estilo de origen que usa Archivados (p. ej. «Correo»).
  - Quitar \`.uppercased()\` en \`Avisos24EncabezadoSeccion\` para que los encabezados se vean en formato normal («Hoy», «Ayer», «Esta semana») igual que las fechas en Pendientes y Archivados.
  - Verificar Dynamic Type (incluyendo tamaños grandes), claro y oscuro, sin recortes ni solapes.

### 3. Corregir el botón blanco vacío al deslizar para descartar (YAL-593)
- En \`Yala/App/Views/Inbox/Avisos24/Avisos24ChipLista.swift\` (alrededor de L123–130): añadir \`.tint(DS.Semantic.errorForeground)\` a la acción \`.trailing\` «Descartar».
- En \`Yala/App/Views/Inbox/InboxView.swift\` (alrededor de L1188–1194): añadir \`.tint(Color.incomeFill)\` o \`.tint(DS.Semantic.successForeground)\` (el que coincida con el verde de aprobación del design system) a la acción \`.leading\` de aprobar borrador en Pendientes.
- Verificar visualmente en modo oscuro y claro que tanto el botón rojo de Descartar en Avisos como el botón verde de Aprobar en Pendientes muestren ícono y texto completamente legibles.

## Diseño · REGLA DURA · MOBBIN EN DISEÑO
Referencias de Mobbin ya inspeccionadas para el diseño de tarjetas individuales de Avisos:
- **Cleo AI:** https://mobbin.com/screens/a4d7c5bf-fd3f-4f4b-855c-1030f40182e5
- **Coinbase:** https://mobbin.com/screens/f53d3d7d-4c84-416c-bc9f-f1673e89e0b3
- **OKX:** https://mobbin.com/screens/a090154d-aef8-461d-bfc4-f6add773aacc

Si necesitas validar algún detalle visual (espaciado, jerarquía de cápsula, contraste en modo oscuro), usa el conector de Mobbin antes de cerrar el ajuste. Mobbin es referencia: respeta siempre el design system de Yala (\`DS.*\`, \`.thCard\`, \`theme.accent\`) y la coherencia con Pendientes y Archivados.

## Qué NO hay que tocar
- Lógica de negocio, generación, programación o persistencia de Avisos.
- Selector completo de subcategorías ni la lista de filas de Bandeja (que ya muestran el ícono correcto).
- Otros flujos de Grupos, Favoritos, Voz o Transacciones fuera de la píldora de subcategoría.
- Backend, Supabase, Cloudflare, gateway o web.

## Cómo se sabe que está bien
- Pruebas unitarias en \`YalaTests/BandejaPulidoIconoAvisos/\` cubriendo la resolución del ícono de subcategoría (subcategoría con ícono propio, subcategoría sin ícono propio usando el de su categoría padre, y fallback a \`"tag"\` cuando ninguno tiene ícono o no hay subcategoría).
- Compilación y pruebas verdes en rama \`2.4\`.
- Capturas verificadas en **modo oscuro y claro** guardadas en \`capturas/\` y listadas en el resumen de cierre cubriendo los tres cambios:
  1. Píldora de subcategoría mostrando el ícono real (p. ej. en «Nuevo gasto» de grupo o edición de Bandeja).
  2. Tarjetas individuales de Avisos alineadas en alto, ícono circular y encabezados con Archivados/Pendientes.
  3. Gesto de deslizar un aviso mostrando el botón rojo de «Descartar» con ícono y texto legibles (y verificación del botón verde de aprobar en Pendientes).

## Entrega
- PR contra rama \`2.4\` en **auto-merge** apenas quede abierto con el CI en marcha (sin esperar el CI ni el merge de otros PRs).
- Incluir en el cuerpo del PR: \`Closes YAL-591\`, \`Closes YAL-592\`, \`Closes YAL-593\`.
- Commits y PR sin firma de IA.

## Pruebas y dispositivos
- Pipeline serial de Yala en la Mini: limpiar (simuladores muertos, DerivedData de sesiones cerradas, cachés de XcodeBuildMCP de worktrees que ya no existen) → compilar UNA vez con \`xcodebuild build-for-testing -jobs 2\` (simulador por su id, \`-derivedDataPath\` propio) sin simulador encendido → encender 1 simulador → correr pruebas filtradas con \`test-without-building -only-testing:…\` → apagarlo. No solapes compilación, simulador y tests.
- Permiso explícito para usar un segundo simulador (tope: 2 simuladores en la Max, 1 en la Mini) o el iPhone 14 de QA por DeviceMCP. Si el iPhone 14 está ocupado (\`python3 ~/.claude/hooks/candado_dispositivo.py estado\`), sigue con simulador sin reintentar en bucle. Reglas obligatorias del iPhone 14 de QA:
  - Solo \`Debug-Dev\` y cuenta \`test@yala-app.pe\`. Nunca instales un build Debug encima del Yala de TestFlight.
  - No toques datos reales ni modifiques los existentes. Todo registro de prueba debe llamarse \`PRUEBA-…\` y borrarse antes de cerrar (lista de lo creado y borrado en el cierre).
  - Nada en Compartido ni en grupos reales. No cierres sesión, no fuerces restaurar, no desinstales, reinstales ni actualices TestFlight.
  - Nunca uses el iPhone 18 Pro Max personal de Jürgen.
- Al arrancar y al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar.

## Reglas de la sesión
- Rama base: \`2.4\`. Haz un solo rebase sobre \`origin/2.4\` al final, antes de abrir el PR, y toma el turno de merge con \`turno_merge.py\`. Nunca esperes el CI ni el merge de otro PR.
- No despliegues nada a Cloudflare/Supabase ni ejecutes envíos reales o SQL en vivo.
- No toques los \`.ckdb\` sin commitear de \`~/Yala\`.
- Nunca declares ni toques \`Yala/\`, \`YalaTests/\`, \`YalaUITests/\` ni \`tickets/\` enteros.
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con \`/cerrar-total\`.

## Paso 0 — decisiones (resueltas en autónomo, bypass, nocturno)

1. **Helper del ícono**: `Subcategory.effectiveIconName` en `Subcategory.swift`. Lee `category` (no `safeCategory`): sin categoría, el placeholder no tiene ícono y además imprime un aviso; el resultado es el mismo («tag»). Un `iconName` vacío o solo espacios cuenta como ausente.
2. **Siete píldoras**: `icon: selectedSubcategory?.effectiveIconName ?? "tag"` en las siete hojas del encargo. El resto de `icon: "tag"` del repo (filtros, presupuestos, exportar, pantallas de éxito) **no** es la píldora de subcategoría elegida: fuera del alcance.
3. **Tarjetas de Avisos**: cada fila pasa a tarjeta propia con el molde de `InboxDraftRowView` (padding `DS.ListRow`, `.thCard`, radio `card`, sombra 6/3, tinte 0,06 sin leer). Separación: los mismos insets de fila que Pendientes (`xs` arriba y abajo, `lg` a los lados) dentro de la `List`; `DS.Spacing.sm` entre tarjetas en el bloque sin `List`. Ícono circular de 40 pt con el color de su nivel, glifo `DS.Typography.label`. Se retira `Avisos24FondoFila` (el bloque unido). El punto índigo de sin leer se queda.
4. **Cápsula de nivel**: la misma forma que la de origen de Archivados (`captionSmall`, gris secundario al 12 %), con el nombre del nivel (Acción / Para saber / Registro), que ya existe localizado. Va bajo el texto, como en Pendientes.
5. **Encabezados**: sin `.uppercased()`, con el mismo estilo que las fechas de Pendientes.
6. **Deslizar**: «Descartar» de Avisos con `.tint(DS.Semantic.errorForeground)`; «Aprobar» de Pendientes con `.tint(Color.incomeFill)` (el verde-turquesa con blanco AA, 5,1:1; `successForeground` es `Color.green`, con peor contraste del blanco).
7. **Pruebas**: unitarias del helper + cableado por lectura del fuente en `YalaTests/BandejaPulidoIconoAvisos/`. Sin XCUITest nuevo (el toca no incluye `YalaUITests/`); se corre `Avisos24UITests` por si el cambio de fila rompe identificadores.
8. **Capturas**: simulador iPhone 17 Pro, claro y oscuro, con `-uitest-avisos24 noLeidos`/`vencido` y la semilla `minimal`.
