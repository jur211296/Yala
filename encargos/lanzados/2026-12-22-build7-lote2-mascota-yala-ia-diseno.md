Yala
# Build 7 · Lote 2: mascota separada del +, Yala IA sin fondo amarillo, jerarquía de Salud financiera, texto de Compartido y orden de Yala IA en Personalización
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: high
card: YAL-678
pruebas-pesadas: si
toca: Yala/App/Views/Shared/GotaVivaSobreElMas.swift, Yala/App/Views/Shared/BotonMas.swift, Yala/App/Views/Panel/FinancialScoreCompactCard.swift, Yala/App/Logic/MascotaGruposFrase.swift, Yala/App/Views/Settings/PersonalizationSettingsView.swift, Yala/App/Views/Settings/YalaIAMascota/YalaIAMascotaSettingsView.swift, YalaTests/Build7Lote2MascotaYalaIA, YalaTests/MascotaGrupos/MascotaGruposFraseTests.swift, capturas/2026-12-21-build7-lote2
release: no

## Contexto
Comentarios visuales de Jürgen del 21-dic-2026 sobre la mascota y Yala IA en la build 7 de 2.4 (t2513u), con su luz verde para encolar todo (t2517u). Card YAL-678 (paraguas YAL-676).
Rama base: 2.4. No esperar CI ni merge de ningún otro PR.

Lo que dijo Jürgen:
- «Siento que sentada sobre el (+) entorpece un poco el clic, quizá podría ser un poquito más grande y flotar sobre un suelo encima del (+), claramente separados, o algo así.»
- «Definitivamente esta horrible la mascota sobre el fondo amarillo para Yala IA.»
- «El texto de salud financiera siento que no tiene “jerarquías”, todo mismo tamaño, no da peso a nada específico.»
- «El texto en compartido no sé si me hace sentido.»
- «Siento que las 4 configuraciones de Yala IA incluido “mascota” podrían reubicarse para darle más visibilidad, peso y orden.»

Hechos verificados en origin/2.4:
1. **Mascota sobre el +.** «GotaVivaSobreElMas» («Views/Shared/GotaVivaSobreElMas.swift») es la opción 6C aprobada el 18-dic: Gota de 48 pt con zona de toque de 48, apoyada 1 pt sobre el borde del círculo del + («se sienta, no flota»). La monta «BotonMas» («Views/Shared/BotonMas.swift», «gotaSentada») con un overlay arriba y un offset negativo; el + tiene círculo «compactFabSize» y hueco de gesto de 62 pt. La zona de toque de la Gota se apoya sobre la parte alta del +, y en Compartido la Gota queda sobre la tarjeta del grupo.
2. **Fondo amarillo.** En la hoja «Nuevo registro» («BotonMasHoja») y en el abanico, «BotonMasCirculo» pinta el círculo con «opcion.relleno»; la opción Yala IA se define con «relleno: .proGoldOnCard» en «Views/Shared/FABStackView.swift» y «Views/Groups/GroupsContainerView.swift», y con la mascota encendida dibuja la Gota (66 % del lado) encima de ese dorado.
3. **Salud financiera en el Panel.** «FinancialScoreCompactCard.dice» marca la primera frase («Tu salud financiera está en 82.») como «.destacado», pero «GotaQueHabla.textoConDestacados» solo le cambia el peso a «subheadlineEmphasized» sobre la base «subheadline»: mismo tamaño y mismo color, por eso se ve todo igual.
4. **Texto de Compartido.** Sale de «Logic/MascotaGruposFrase.swift» (punto 21, opción A de Jürgen del 14-dic) y lo muestra «GroupSummaryHeader.mascotaFrase». Reglas actuales: máximo 3 frases («maxFrases = 3») y luego «Hay más saldos en tus otros grupos.»; lo que te deben nunca lleva importe junto a un nombre y con una sola persona no la nombra; lo que debes sí lleva nombre e importe. Por eso se lee «Te deben en Jurpi ❤️. Tú le debes S/ 3,249.35 a Pía en Jurpi ❤️. …», repitiendo el grupo y sin decir cuánto te deben.
5. **Personalización.** «Settings/PersonalizationSettingsView.swift» tiene cuatro filas de Yala IA repartidas: «Tono de Yala IA» (abre la hoja de personalización del chat) y «Qué sale en el resumen» (controla Estadísticas › Resumen) juntas; después de «Iconos coloridos», una fila de navegación «Yala IA ›» que abre «YalaIAMascotaSettingsView» (la mascota: «Mostrar a Yala IA» y «Dónde aparece»); y después otra fila «Yala IA» con interruptor («widget.chatFab.toggle», «chatFABVisible»: «Muestra el botón de Yala IA en las pantallas principales»). Dos filas se llaman igual y significan cosas distintas.

## Qué hay que hacer
1. **Mascota y +:** separar la mascota del +, un poco más grande, flotando claramente encima del + sobre un suelo o sombra propio, con un espacio visible entre ambos. Que no robe toques al + ni al mantener pulsado, y que no tape montos ni contenido (revisar Panel y Compartido, donde hoy queda sobre una tarjeta). Conservar que tocarla abre Yala IA y sus reglas actuales (se oculta con el abanico abierto, respeta «chatFABVisible», la mascota apagada y el candado de Pro).
2. **Botón Yala IA de «Nuevo registro»:** quitar el fondo amarillo detrás de la mascota y darle un acabado limpio, en la hoja y en el abanico, claro y oscuro. Cambiarlo dentro de «BotonMas.swift» (por ejemplo, en «BotonMasCirculo» cuando es Yala IA con Gota), sin editar «FABStackView.swift» ni «GroupsContainerView.swift».
3. **Jerarquía de Salud financiera:** dar peso claro a lo principal del globo (la nota y su estado) frente al paso sugerido y a la línea de lo que la nota no ve, con tamaño, peso o color dentro de los tokens de Yala. Hacerlo en «FinancialScoreCompactCard.swift» sin cambiar el componente compartido «GotaQueHabla» si se puede evitar.
4. **Texto de Compartido:** reescribir la frase para que se entienda de un vistazo: sin repetir el mismo grupo, diciendo con claridad quién debe a quién, y con un cierre natural cuando hay más saldos. Mantener que no toma partido y que respeta «Ocultar montos». Actualizar «MascotaGruposFraseTests». Si el cambio contradice la opción A del 14-dic, dejarlo anotado en el PR para que Jürgen lo vea.
5. **Personalización:** juntar las configuraciones de Yala IA y de la mascota en una sola sección propia, con nombres que no se repitan (por ejemplo, distinguir «Mascota de Yala IA» del interruptor del botón), en un orden claro. No cambiar qué hace cada ajuste ni sus valores guardados.
6. Usa **Mobbin** como referencia de diseño en todos estos puntos y respeta los tokens de Yala.
7. Capturas antes/después en claro y oscuro en «capturas/2026-12-21-build7-lote2/».

## Reglas de compilación, simuladores y limpieza
- Permiso explícito para hasta **2 simuladores en la Max o 1 en la Mini**, o el **iPhone 14 de QA por DeviceMCP** (sin reintentar en bucle si sale ocupado).
- Compilar una sola vez y correr pruebas filtradas sin recompilar.
- Al lanzar y al cerrar, borrar sin preguntar el DerivedData de este worktree y las cachés de XcodeBuildMCP de worktrees retirados/mergeados; apagar y limpiar los simuladores abiertos por esta sesión.

## Qué NO hay que tocar
- La hoja «Tu salud financiera», las pestañas dentro de un grupo y los resúmenes con IA de Tendencias y Distribución (lote 3).
- Las hojas de ayuda de widgets, «Ir a» de Estadísticas, «Presupuestos para ti» e Integraciones (lote 1).
- Cálculos de salud, saldos de grupos y preferencias guardadas.
- «Yala/App/Models/SessionState.swift» y «Yala/Utils/L10n.swift» (los toca otra sesión en cola): claves nuevas en tablas .strings propias (p. ej. MascotaGrupos.strings) en los 16 idiomas.
- gateway/, webapp/, Web/.

## Cómo se sabe que está bien
- La mascota queda separada del + y el + se toca completo; no tapa montos en Compartido.
- El botón Yala IA de «Nuevo registro» ya no tiene fondo amarillo detrás de la mascota.
- El globo de Salud financiera tiene jerarquía visible.
- El texto de Compartido se entiende sin repetir grupos.
- Personalización muestra las configuraciones de Yala IA y la mascota juntas y sin nombres repetidos.
- Compila limpio y pruebas en verde. Commits y PR sin firma de IA.
- Abrir PR hacia 2.4 y dejarlo en auto-merge apenas queda abierto con el CI en marcha (sin esperar CI ni merge).
- Terminar con /cerrar-total.

## Paso 0

Sesión nocturna: las dudas se contestaron solas; ninguna es vital.

1. **¿Dónde flota la mascota?** Encima del «+», en la misma columna, de 56 pt (antes 48), de pie sobre una plataforma
   propia. Su zona de toque termina donde empieza la del «+» (62 pt): no se cruzan. A la izquierda del «+» taparía menos,
   pero Jürgen dijo «encima».
2. **¿Cómo no tapa montos?** Todo lo que flota tapa algo a mitad del scroll, igual que el «+». Lo que se garantiza es
   que al final de la página la última fila sube por encima de la mascota: el margen de abajo crece solo si la mascota
   está puesta; sin ella sigue en los 71 pt que Jürgen pidió el 2-dic.
3. **¿Qué va detrás de la Gota en «Nuevo registro» y en el abanico?** Un círculo del color de las tarjetas, sin dorado.
   Con la mascota apagada sigue la chispa sobre dorado, que es la de siempre.
4. **¿Cómo se jerarquiza la nota de salud?** Tres niveles dentro del mismo globo: la nota en `headline`, el paso en
   `subheadline` secundario y lo que la nota no ve en `caption`. Con la parte `.rico` que `GotaQueHabla` ya tiene, sin
   tocar el componente.
5. **¿Qué dice Compartido?** Una línea por grupo, con quién y cuánto en los dos sentidos, dos grupos como mucho y un
   cierre. **Cambia la opción A del 14-dic**: antes lo que te deben no llevaba importe ni, con una sola persona, su
   nombre. Se nombra igual a los dos lados, así que sigue sin tomar partido.
6. **¿Dónde va Yala IA en Personalización?** Primera sección, con título propio: botón, mascota, tono y resumen. No
   cambia ninguna preferencia.
7. **Mobbin:** sin sesión iniciada en Chrome de la Mini. Se usan las referencias de Mobbin guardadas en
   `docs/propuestas/2026-12-18-revision-profunda-mascota-fable-mobbin/`.
