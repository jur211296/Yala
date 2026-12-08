Yala
# Asistentes que vuelven bien al resumen, «Guardar» que no tapa el monto en el SE y favoritos de transferencia con el ícono de su cuenta (2.4)
---
toca: Yala/App/Views/Shared/AsistenteCreacion/AsistenteCreacionNavegador.swift, Yala/App/Views/Shared/AsistenteCreacion/AsistenteCreacionView.swift, Yala/App/Views/Shared/AsistenteCreacion/AsistenteCreacionPiezas.swift, Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/, Yala/App/Views/Favorites/AsistenteFavorito/, Yala/App/Views/Favorites/FavoriteRowView.swift, Yala/App/Views/Favorites/FavoritesListView.swift, Yala/App/Views/Transactions/Components/FavoriteChipsRow.swift, Yala/App/Views/Transactions/Components/NuevoRegistroB1Pieces.swift, Yala/App/Views/Transactions/Components/MontoDelBotonGuardar.swift, Yala/App/Views/Transactions/NewTransactionView.swift, Yala/Resources/de.lproj/AsistenteFavorito.strings, Yala/Resources/en-GB.lproj/AsistenteFavorito.strings, Yala/Resources/en.lproj/AsistenteFavorito.strings, Yala/Resources/es-419.lproj/AsistenteFavorito.strings, Yala/Resources/es-AR.lproj/AsistenteFavorito.strings, Yala/Resources/es-ES.lproj/AsistenteFavorito.strings, Yala/Resources/es.lproj/AsistenteFavorito.strings, Yala/Resources/fr.lproj/AsistenteFavorito.strings, Yala/Resources/it.lproj/AsistenteFavorito.strings, Yala/Resources/ja.lproj/AsistenteFavorito.strings, Yala/Resources/nl.lproj/AsistenteFavorito.strings, Yala/Resources/pl.lproj/AsistenteFavorito.strings, Yala/Resources/pt-BR.lproj/AsistenteFavorito.strings, Yala/Resources/pt-PT.lproj/AsistenteFavorito.strings, Yala/Resources/pt.lproj/AsistenteFavorito.strings, Yala/Resources/zh-Hans.lproj/AsistenteFavorito.strings, Yala/Resources/de.lproj/AsistentePresupuesto.strings, Yala/Resources/en-GB.lproj/AsistentePresupuesto.strings, Yala/Resources/en.lproj/AsistentePresupuesto.strings, Yala/Resources/es-419.lproj/AsistentePresupuesto.strings, Yala/Resources/es-AR.lproj/AsistentePresupuesto.strings, Yala/Resources/es-ES.lproj/AsistentePresupuesto.strings, Yala/Resources/es.lproj/AsistentePresupuesto.strings, Yala/Resources/fr.lproj/AsistentePresupuesto.strings, Yala/Resources/it.lproj/AsistentePresupuesto.strings, Yala/Resources/ja.lproj/AsistentePresupuesto.strings, Yala/Resources/nl.lproj/AsistentePresupuesto.strings, Yala/Resources/pl.lproj/AsistentePresupuesto.strings, Yala/Resources/pt-BR.lproj/AsistentePresupuesto.strings, Yala/Resources/pt-PT.lproj/AsistentePresupuesto.strings, Yala/Resources/pt.lproj/AsistentePresupuesto.strings, Yala/Resources/zh-Hans.lproj/AsistentePresupuesto.strings, Yala/Resources/de.lproj/NuevoRegistroB1.strings, Yala/Resources/en-GB.lproj/NuevoRegistroB1.strings, Yala/Resources/en.lproj/NuevoRegistroB1.strings, Yala/Resources/es-419.lproj/NuevoRegistroB1.strings, Yala/Resources/es-AR.lproj/NuevoRegistroB1.strings, Yala/Resources/es-ES.lproj/NuevoRegistroB1.strings, Yala/Resources/es.lproj/NuevoRegistroB1.strings, Yala/Resources/fr.lproj/NuevoRegistroB1.strings, Yala/Resources/it.lproj/NuevoRegistroB1.strings, Yala/Resources/ja.lproj/NuevoRegistroB1.strings, Yala/Resources/nl.lproj/NuevoRegistroB1.strings, Yala/Resources/pl.lproj/NuevoRegistroB1.strings, Yala/Resources/pt-BR.lproj/NuevoRegistroB1.strings, Yala/Resources/pt-PT.lproj/NuevoRegistroB1.strings, Yala/Resources/pt.lproj/NuevoRegistroB1.strings, Yala/Resources/zh-Hans.lproj/NuevoRegistroB1.strings, YalaTests/LoteAsistentes24/, YalaUITests/LoteAsistentes24/, capturas/2026-12-07-lote-asistentes-y-nuevo-registro-2-4/, tickets/backlog/2026-12-07-lote-asistentes-y-nuevo-registro-2-4.md, tickets/done/2026-12-07-lote-asistentes-y-nuevo-registro-2-4.md
esfuerzo: medium
cierre: cierra-sola
card: tablero-asistente-de-favorito-si-cambias-de-gast-zvtu
---

Pedido de Jürgen (7-dic, 18:21 Lima): «Ok encola», sobre un lote de cuatro arreglos pequeños para 2.4 que dejaron sesiones anteriores. Va en un solo PR. Cards (enlaza las cuatro al PR):
- `tablero-asistente-de-favorito-si-cambias-de-gast-zvtu` (arreglo 1)
- `tablero-en-los-asistentes-atras-desde-el-resumen-ztn0` (arreglo 2)
- `tablero-en-el-iphone-se-con-letra-grande-el-boto-zqzy` (arreglo 3)
- `tablero-los-favoritos-de-transferencia-usan-el-i-9ffx` (arreglo 4)

Esta sesión arranca después de la subida definitiva de 2.3.1 a TestFlight, para que nada de este lote entre en esa build.

## 1. Asistente: de gasto a transferencia desde el resumen tiene que preguntar a qué cuenta va
Hoy, en el asistente de nuevo favorito, si desde el resumen cambias el tipo de gasto a transferencia, `AsistenteCreacionNavegador` vuelve directo al resumen porque la pregunta siguiente «ya está contestada» con el destino sugerido (`AsistenteFavoritoLogica.destinoSugerido`). El usuario nunca elige la cuenta de destino.
- Cuando un cambio desde el resumen abre preguntas que antes no estaban en la lista de pasos (como `destino` al pasar a transferencia), esas preguntas se hacen antes de volver al resumen. La sugerida puede venir marcada, pero se muestra.
- Revisa los demás asistentes que usan el mismo navegador (cuenta, grupo, pago planificado, presupuesto) y confirma que siguen igual o que ganan lo mismo sin romperse.
- Prueba unitaria que caiga sin el arreglo (mutante) y una de interfaz del flujo.

## 2. «Atrás» desde el resumen tiene que devolver al resumen
Hoy, tras «Atrás» desde el resumen, el patrón compartido vuelve a recorrer en orden todas las preguntas siguientes en vez de volver al resumen. Pasa igual en el asistente de presupuesto.
- Si lo que viene después ya estaba contestado, «Siguiente» vuelve al resumen. Si el cambio invalida una respuesta posterior, solo se pregunta esa.
- Pruebas en el navegador compartido y en el de presupuesto, con mutante. Lo menor y reversible del comportamiento lo decides tú y lo anotas.

## 3. iPhone SE con letra grande: «Guardar» no tapa el monto en Nuevo registro
Con el texto más grande en el iPhone SE, el monto queda bajo la barra de «Guardar» y tampoco sirve para desplazar el formulario arrastrando.
- El monto se ve entero sobre la barra y el formulario se desplaza también arrastrando desde el monto. En los demás tamaños de pantalla y de letra, Nuevo registro se ve igual que hoy.
- Ojo con la decisión ya tomada de plegar los favoritos con el teclado abierto en el SE: no la deshagas.
- Prueba de interfaz en el SE con la letra más grande, y capturas antes y después.

## 4. Favoritos de transferencia con el ícono y el color de su cuenta de destino
Hoy todos los favoritos de transferencia llevan el mismo ícono ⇄ (`FavoriteChipsRow.swift`), y en la fila de solo íconos de Nuevo registro no se distinguen. Decidido: cada favorito de transferencia usa el ícono y el color de su cuenta de destino. Si no tiene destino o la cuenta ya no existe, se queda el ⇄ de hoy.
- Aplica en Nuevo registro y en la lista de favoritos. El nombre que lee VoiceOver sigue diciendo que es una transferencia.
- Prueba del estilo con y sin destino, y capturas.

## Reglas
- La rama `2.4` ya existe (abierta el 7-dic desde 2.3.1, con el tag `v2.3.1` en la build 5 enviada a revisión). Trabaja en un worktree propio desde `origin/2.4` y abre el PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI. Commits y PR van sin firma de IA.
- Pipeline serial de la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender un simulador, probar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Corre solo las pruebas que toca el cambio; la suite completa, una vez al final.
- Pruebas en Yala Dev, solo con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques. Tienes permiso para un segundo simulador o para el iPhone 14 de QA por DeviceMCP. El iPhone 14 tiene la cuenta de Google REAL de Jürgen con TestFlight: no modifiques ni borres datos que ya existan; los datos de prueba se llaman `PRUEBA-…`, se borran antes de cerrar y se listan en el cierre; nunca crees nada en Compartido ni en grupos; nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. Las pruebas para el simulador apuntan al simulador, nunca al iPhone 14 por error. El iPhone 18 Pro Max personal de Jürgen no se usa nunca.
- Si cambian textos, van en los 16 archivos de idioma (10 idiomas y sus variantes regionales) de la tabla que corresponda, todos en el `toca:`.
- Guarda `capturas/2026-12-07-lote-asistentes-y-nuevo-registro-2-4/antes.png` y `despues.png` (y las que hagan falta por arreglo).
- Si algo necesario queda fuera del `toca:`, avisa con `BLOQUEANTE:` y di qué archivo es.
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- No te saltes pasos. Lo menor y reversible lo decides tú y lo anotas.
- Ticket por archivo en backlog, que pasa a done al cerrar. Cada ticket nuevo que abras lleva su card en el tablero, enlazada.
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario, con las capturas.
- Secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección», si aplica.
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, nocturno)

1. **Base**: `origin/2.4` existe y apunta al mismo commit que `origin/2.3.1` (medido). PR contra `2.4`.
2. **Arreglos 1 y 2, un solo cambio en el navegador compartido**: con «vuelta al resumen» pendiente, «Siguiente» para
   en la primera pregunta sin contestar y, si no queda ninguna, en el resumen. «Atrás» desde el resumen deja esa vuelta
   pendiente. Un cambio que invalida una respuesta la des-contesta (`olvidarRespuesta`): en el favorito, cambiar de tipo
   olvida la categoría y, si el nombre era el propuesto, el nombre. Lo ganan los cinco asistentes; ninguno depende del
   orden viejo (medido con grep de `respondidos`).
3. **Menor y reversible**: el destino sugerido llega marcado al preguntarlo (ya lo hacía `alEntrar(.destino)`).
4. **Dos pruebas viejas fijaban el comportamiento malo** (`AsistenteFavoritoTests`, `AsistentePresupuestoTests`): se
   ajustan, fuera del `toca:`. Nadie más las toca (`turno_merge.py ver`: ninguna sesión ni PR).
5. **Arreglo 4**: medido, Nuevo registro ya usaba el ícono del destino desde la hoja B1 (`IconFavoriteStyle`); faltaba
   la lista de favoritos. Se une en `FavoriteChipStyle` (una sola regla) y VoiceOver dice «Transferencia» en los dos.
   Una cuenta borrada (`isDeleted`) o sin destino → ⇄. Sin textos nuevos: se usa `TransactionType.transfer.displayName`.
6. **Arreglo 3**: se reproduce primero en un iPhone SE (3.ª gen) a AX5 y se decide con la medida; no se toca el plegado
   de favoritos con teclado.
