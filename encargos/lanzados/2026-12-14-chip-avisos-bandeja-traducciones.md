Yala
# Bandeja: los textos nuevos del chip «Avisos» en los otros 14 idiomas (pieza 3 de 3)
card: YAL-433
depende: Yala/chip-avisos-bandeja-construir
toca: Yala/Resources/de.lproj/Avisos24.strings, Yala/Resources/en-GB.lproj/Avisos24.strings, Yala/Resources/es-419.lproj/Avisos24.strings, Yala/Resources/es-AR.lproj/Avisos24.strings, Yala/Resources/es-ES.lproj/Avisos24.strings, Yala/Resources/fr.lproj/Avisos24.strings, Yala/Resources/it.lproj/Avisos24.strings, Yala/Resources/ja.lproj/Avisos24.strings, Yala/Resources/nl.lproj/Avisos24.strings, Yala/Resources/pl.lproj/Avisos24.strings, Yala/Resources/pt-BR.lproj/Avisos24.strings, Yala/Resources/pt-PT.lproj/Avisos24.strings, Yala/Resources/pt.lproj/Avisos24.strings, Yala/Resources/zh-Hans.lproj/Avisos24.strings, tickets/done/2026-12-14-bandeja-chip-avisos-traducciones.md
esfuerzo: high
cierre: cierra-sola

## Contexto
La pieza 1 (card YAL-431, ya cerrada cuando arranques) construyó el chip «Avisos» de la Bandeja (variante B de las maquetas de PR #1474, aprobada por Jürgen el 14-dic a las 9:05 Lima) y dejó sus textos nuevos solo en `Yala/Resources/es.lproj/Avisos24.strings` y `en.lproj`. Esta pieza los lleva a los otros 14 idiomas.

## Qué se pide
1. Compara las claves de `es.lproj/Avisos24.strings` con cada uno de los otros 14 y agrega las que falten, traducidas con el tono de cada idioma (en `es-AR` con voseo, como el resto de ese archivo; `es-ES` y `es-419` según su archivo).
2. Que el chip, la franja «Por vencer» y los grupos por día quepan en iPhone SE con texto grande en alemán y en el idioma más largo; si no caben, abrevia la traducción, no el código.
3. Corre la prueba de textos completos que exista y la de Avisos24, compilando una vez y filtrando.
4. Nota de cierre en `tickets/done/2026-12-14-bandeja-chip-avisos-traducciones.md`, enlazada a la card.

## Qué NO hay que tocar
- Código de la app ni `es.lproj`/`en.lproj` (salvo un error claro, que anotas). Nada fuera del toca.

## Cómo se sabe que está bien
- Los 16 idiomas tienen todas las claves nuevas; prueba de textos en verde; capturas del chip en alemán y japonés en el artifact.

## Pruebas y dispositivos
- Compila UNA vez con `xcodebuild build-for-testing` (simulador por su id y `-derivedDataPath` propio) y corre cada prueba filtrada con `test-without-building -only-testing:...` sobre esa compilación. Recompila solo cuando cambie el código. La suite completa de lo tocado va una sola vez antes del PR.
- Pipeline serial de la Mini: limpiar, compilar con -jobs 2 sin simulador encendido, encender, probar, apagar.
- Tienes permiso explícito para un segundo simulador o para el iPhone 14 de QA por DeviceMCP, solo con la configuración `Debug-Dev` (Yala Dev). Nunca instales una build `Debug` encima de la Yala de TestFlight en el iPhone 14 (comparten bundle id). Nunca uses el iPhone personal de Jürgen. Yala Dev solo con test@yala-app.pe; no pidas ni busques su contraseña. Si el iPhone 14 está ocupado (candado), sigue con simulador.
- Al cerrar: apaga y borra los simuladores que usaste, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees retirados, sin preguntar.

## Reglas de la sesión
- Nadie contesta preguntas: elige lo recomendado.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge de otro PR.
- Entregable: artifact visual de Claude con el antes y el después (o capturas del chip traducido) (capturas claro y oscuro en la carpeta de capturas del toca), nunca Markdown ni PDF.
- Todo ticket nuevo lleva su card creada o enlazada en el tablero.
- Tope de 5 compactaciones: si llegas, cierra lo estable con un PR parcial y deja la continuación.
- El cierre lleva las secciones «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

1. **Base de la rama.** La pieza 1 (PR del chip, en cola de auto-merge) no había entrado en `2.4`: las claves en español
   solo existían en su rama. → La rama avanza por fast-forward hasta la de la pieza 1 y el PR va contra `2.4`; al entrar
   la pieza 1, el diff se reduce a lo mío.
2. **Qué claves.** Diferencia de `es.lproj/Avisos24.strings` de la pieza 1 contra cada idioma: las mismas 6 en los 14
   (`porVencer`, `dia.hoy|ayer|estaSemana|antes`, `leido`). El nombre del chip ya estaba traducido.
3. **Vocabulario.** Los días reusan `date.today`/`date.yesterday`/`period.thisWeek` de cada idioma. «Por vencer» cubre
   también lo vencido: en de/nl/pl, la palabra que abarca ambos. Comentarios en español, como el resto de esos ficheros.
4. **Comprobar que cabe.** SE 3.ª gen. propio, texto XXXL, alemán y japonés claro/oscuro + polaco e italiano (los más
   largos). Si algo no cabe, se abrevia la traducción.
5. **Capturas.** El `toca:` no trae carpeta de capturas: van a `~/Claude/entregas/…/evidencia/` y al artifact, no al repo.
6. **Pruebas.** Paridad de textos + lógica de Avisos (unitarias) y la interfaz que elija `interfaz-de-lo-tocado.py`
   contra la rama de la pieza 1.
