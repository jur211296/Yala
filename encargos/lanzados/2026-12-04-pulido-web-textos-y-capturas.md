Yala
# Pulir la web rediseñada y las capturas: textos de la ayuda sin respaldo, privacidad de la portada, ticket de promesas Pro, datos de ejemplo, vocabulario de la app y Novedades de cinco tarjetas
---
toca: Web/src/content/home.ts, Web/src/content/help.ts, Web/src/content/guides.ts, Web/src/content/featuresNew.ts, Web/src/components/home/Home.astro, Web/src/i18n/translations.ts, Yala/Seed/DevSeedDrafts.swift, Yala/Seed/DevSeedBudgets.swift, Yala/Seed/DevSeedBudgetStates.swift, Yala/Seed/DevSeedAccounts.swift, Yala/Seed/DevSeedFicha.swift, Yala/Seed/DevSeedService.swift, YalaTests/PulidoWebCapturas231/, tickets/backlog/2026-11-20-web-promete-beneficios-pro-que-la-app-no-tiene.md, tickets/done/2026-11-20-web-promete-beneficios-pro-que-la-app-no-tiene.md, tickets/backlog/2026-12-04-pulido-web-textos-y-capturas.md, tickets/done/2026-12-04-pulido-web-textos-y-capturas.md, encargos/lanzados/2026-12-04-pulido-web-textos-y-capturas.md, Yala/App/Views/WhatsNew/WhatsNewConfig.swift, Yala/App/Views/WhatsNew/Novedades23Texto.swift, Yala/Resources/de.lproj/Novedades23.strings, Yala/Resources/en-GB.lproj/Novedades23.strings, Yala/Resources/en.lproj/Novedades23.strings, Yala/Resources/es-419.lproj/Novedades23.strings, Yala/Resources/es-AR.lproj/Novedades23.strings, Yala/Resources/es-ES.lproj/Novedades23.strings, Yala/Resources/es.lproj/Novedades23.strings, Yala/Resources/fr.lproj/Novedades23.strings, Yala/Resources/it.lproj/Novedades23.strings, Yala/Resources/ja.lproj/Novedades23.strings, Yala/Resources/nl.lproj/Novedades23.strings, Yala/Resources/pl.lproj/Novedades23.strings, Yala/Resources/pt-BR.lproj/Novedades23.strings, Yala/Resources/pt-PT.lproj/Novedades23.strings, Yala/Resources/pt.lproj/Novedades23.strings, Yala/Resources/zh-Hans.lproj/Novedades23.strings, tickets/backlog/2026-12-04-novedades-2-3-cinco-tarjetas.md, tickets/done/2026-12-04-novedades-2-3-cinco-tarjetas.md, YalaTests/WhatsNewLaunchLogicTests.swift, YalaUITests/Flows/WhatsNewLaunchUITests.swift
esfuerzo: medium
cierre: cierra-sola
depende: Yala/hallazgos-del-barrido-2-3-1
card: tablero-pulido-de-la-web-y-las-capturas-textos-s-uxj1
---

Pedido de Jürgen (4-dic, 15:00 Lima, mensaje t2245u): «Todos los lotes de hallazgos mételos al final de la cola». Tercero de tres lotes. Un solo PR contra `2.3.1` y un solo cierre. **Nada se publica en producción:** el rediseño de la web (PR 1327) está mergeado en `2.3.1` y sin publicar, y la salida de la web a producción es otra decisión de Jürgen.

## Contexto
El rediseño completo de yala-app.pe (PR 1327, mergeado hoy en `2.3.1`) reescribió casi todas las páginas. Cuatro hallazgos nacieron antes o durante él, así que **la sesión primero confirma qué sigue visible** y solo arregla lo que siga. Lo que Frank ya comprobó (15:00 Lima, contra `origin/2.3.1`, solo lectura):

- **Insignias de la ayuda «Respuesta rápida» y «Soporte personalizado» sin respaldo.** La ayuda nueva (`Web/src/content/help.ts`) ya las deja fuera a propósito (comentario de cabecera). Pero el archivo viejo `Web/src/i18n/translations.ts` aún trae `supportTrustBadge2: 'Soporte personalizado'` y, en inglés y otros idiomas, sus equivalentes. Falta ver si alguna página las sigue pintando.
- **Privacidad de la portada que solo nombra el archivo** («No nos conectamos a tu banco. Importas tú, cuando quieras, desde un archivo.»). La portada nueva (`Web/src/content/home.ts`) ya habla del Apple Pay, el aviso y el correo del banco y de Tu IA. La frase vieja sigue en `translations.ts` (`v3Priv2`, en todos los idiomas). Falta ver si alguna página la sigue pintando.
- **Ticket de promesas Pro desfasado** (`tickets/backlog/2026-11-20-web-promete-beneficios-pro-que-la-app-no-tiene.md`). Apunta a `pricingPro4` «Reportes avanzados», `pricingPro5` «Acceso adelantado…» y `pricingPro6` «Iconos premium + soporte prioritario», que están en `translations.ts`. Según el hallazgo de la propuesta previa (PR 1322), esos tres textos no se pintan en ninguna página; los que sí se veían eran el párrafo de Pro de la portada y dos textos de la ayuda, que el rediseño reescribió. El ticket tiene que decir lo real.
- **Datos de ejemplo raros en las capturas** (hallazgo del cierre del rediseño, hoy 13:34): borradores con la categoría «Accesorios y juguetes», un presupuesto «Maia» y el aviso «Cuenta Principal en negativo». Esto sí es de la app (semilla de desarrollo en `Yala/Seed/`), no de la web, y como nació en el rediseño sigue vigente.

**Decisiones de Jürgen de hoy (mensaje t2245u) que entran en este lote:**
1. **La rotación automática del bloque «Compartido» de la portada se queda.** No la toques.
2. **En la web manda el vocabulario de la app:** «Guardar» y «tu cuenta de Yala» (no «Tú confirmas» ni «tu cuenta en la nube»). La política de privacidad y los términos conservan su redacción legal y no se reescriben; solo comprueba que lo que diga la web no los contradiga (si hay contradicción real, déjala escrita en el cierre como pendiente para Jürgen y no cambies el texto legal).
3. **La guía del «anuncio dentro de la app» es la del aviso del banco** (confirmado por Jürgen). La guía se llama y se describe así; no hay otra.

## Qué se pide
1. **Confirmar qué sigue visible.** Recorre las páginas del build de la web (por ejemplo `Web/dist` tras `npm run build`, o el preview del PR) y busca, en todos los idiomas que se publican, las insignias «Respuesta rápida», «Soporte personalizado» y «soporte prioritario», las frases «Reportes avanzados» y «Acceso adelantado», y la frase de privacidad que solo nombra el archivo. Por cada una: visible (en qué página e idioma) o no visible (solo texto muerto en un archivo).
2. **Si algo sigue visible, quitarlo o reescribirlo** con lo que la app sí tiene (las ocho puertas Pro reales: voz, foto/PDF, Yala IA, resúmenes con IA, cuentas, presupuestos, temas Pro, iconos premium), en todos los idiomas que lo pinten. La privacidad de la portada dice que Yala no se conecta al banco ni lee el correo y nombra Apple Pay, el aviso del banco, el correo del banco y Tu IA (sin inventar nada que la política no diga).
3. **Si es texto muerto** (no se pinta en ninguna página), bórralo de `translations.ts` solo si tienes certeza de que nadie lo usa (búscalo por clave en todo `Web/`); si hay duda, déjalo y dilo. No toques claves que se pintan.
4. **Ticket de promesas Pro.** Actualízalo con lo medido hoy (qué se pinta y qué no) y pásalo a `done/` si ya no hay promesa sin respaldo visible; si queda alguna visible y no la arreglaste, déjalo en `backlog/` con eso.
5. **Vocabulario de la web (decisión 2).** Recorre `home.ts`, `help.ts`, `guides.ts`, `featuresNew.ts` y `Home.astro` (y lo que `translations.ts` pinte aún): comprueba primero en las cadenas de la app (`Yala/Resources/es.lproj/Localizable.strings`, solo lectura) las palabras reales («Guardar», «tu cuenta de Yala», «Bandeja») y alinea la web con ellas en todos los idiomas que ya tengan esos textos. «Tu cuenta en la nube» pasa a «tu cuenta de Yala» y «Tú confirmas» pasa a «Guardar» donde describan lo que hace la app; no cambies precios, planes, ni lo legal. Guía del aviso del banco: que no quede ningún «anuncio dentro de la app» con otro sentido.
6. **Datos de ejemplo de las capturas.** En la semilla de desarrollo (`Yala/Seed/DevSeedDrafts.swift`, `DevSeedBudgets.swift`, `DevSeedBudgetStates.swift`, `DevSeedAccounts.swift`, `DevSeedFicha.swift`, `DevSeedService.swift`) ubica los tres detalles y déjalos coherentes: los borradores con una categoría que cuadre con su comercio; el presupuesto «Maia» con un nombre neutro de la app; y que «Cuenta Principal» no salga en negativo en los datos de la ficha. **Antes de renombrar nada, busca con `grep` todo uso de esos nombres en `YalaTests/` y `YalaUITests/`:** si una prueba depende del nombre o del saldo, cámbiala solo en eso (el nombre o el dato) y lista las pruebas tocadas en el PR y en el cierre; si el cambio rompe la lógica de una prueba, no lo apliques y explícalo. Una prueba nueva en `YalaTests/PulidoWebCapturas231/` que fije los tres datos de la semilla. No vuelvas a generar capturas ni videos de la web ni toques `Web/Screenshots/` ni `marketing/`.
7. **Novedades al actualizar: de ocho tarjetas a cinco (decisión de Jürgen, 2026-12-04).** La hoja de Novedades que ven quienes actualizan a 2.3.x (`WhatsNewConfig.version2_3`, textos en `Novedades23.strings`) queda con estas cinco tarjetas y en este orden, sin la del iPhone Duo:
   1. «Tus cuentas, como tarjetas»: título y texto sin cambios.
   2. «Grupos más fáciles»: sin cambios.
   3. «Cuánto puedes gastar hoy»: sin cambios.
   4. «Registros más ágiles»: sin cambios.
   5. Nueva tarjeta general, clave `more`, título «Y mucho más», texto (es-419): «Tu nota de salud mira cuánto te queda de lo que entra, ves cuánto suman tus gastos hormiga y puedes ocultar tus montos con el ojo del Panel. Además, cientos de mejoras para que Yala vaya más rápido y sin trabas.» Icono a tu criterio (por ejemplo `sparkles`), color de sistema.
   Se quitan de la hoja `duo`, `health`, `ant` y `hide` (sus claves pueden quedar en el .strings solo si algo más las usa; si no, bórralas). Traduce la tarjeta nueva a los 16 `.lproj` con el tono de cada idioma (es-ES y es-AR con sus variantes, sin inventar funciones). Ajusta `Novedades23Texto.claves`, `WhatsNewLaunchLogicTests` y `YalaUITests/Flows/WhatsNewLaunchUITests.swift` solo si cuentan o nombran tarjetas. Una prueba en `YalaTests/PulidoWebCapturas231/` que fije las cinco claves y su orden. Captura `capturas/antes-novedades.png` y `despues-novedades.png` de la hoja en el simulador (es-419). Ticket propio `tickets/.../2026-12-04-novedades-2-3-cinco-tarjetas.md` con su card.
8. **Un solo PR** contra `2.3.1`, en auto-merge, con un ticket por arreglo en `tickets/` (un archivo cada uno) con su card, y la card de `card:` al día. Un solo rebase sobre `origin/2.3.1` justo antes de empujar. Compila la web (`npm run build`) y corre las pruebas que ya corre el CI de la web. Cambios visibles en la web llevan `capturas/antes.png` y `despues.png` (del build o del preview), listadas en el cierre.
9. No cierres con el PR abierto: espera a verlo mergeado en `2.3.1`; si hay conflicto o el CI falla, arréglalo tú. Si pasados ~90 min sigue en CI de macOS sin fallo, cierra y di la hora estimada.
10. Pruebas de interfaz: solo si el cambio de la semilla rompe alguna; la suite completa, una sola vez al final.

## Qué NO hay que tocar
- Solo lo de `toca:`. No publiques nada: ni deploy de la web, ni producción de iCloud, Supabase, Worker o conector. No toques `Web/Screenshots/`, `marketing/` (es de Lola), la política de privacidad ni los términos (`PrivacyPage.astro`, `TermsPage.astro` y sus páginas por idioma), ni precios o planes.
- No cambies la rotación del bloque «Compartido» de la portada.
- No cambies la versión ni subas a TestFlight. No grabes los videos de las guías de la web (otro encargo, que Jürgen aún no autorizó).
- Sin firma de IA. Todo texto en español neutro latinoamericano (nada de vosotros, ordenador ni móvil); en los demás idiomas, el vocabulario ya usado por la app en ese idioma.

## Cómo se sabe que está bien
- Por cada uno de los cuatro hallazgos: visible y arreglado (con captura antes/después) o «ya resuelto por el rediseño» con la evidencia (página, idioma o ausencia en el build).
- La web usa «Guardar» y «tu cuenta de Yala» de forma consistente con la app, sin tocar lo legal; la guía del aviso del banco está bien nombrada.
- La semilla ya no deja «Accesorios y juguetes» en borradores ajenos a esa categoría, ni el presupuesto «Maia», ni «Cuenta Principal» en negativo, con una prueba que lo fija y sin pruebas existentes rotas.
- El ticket de promesas Pro dice lo real y está en `done/` si corresponde.
- El PR está mergeado en `2.3.1` con CI verde y la web sin publicar; las cards y los tickets al día.


## Cómo trabajar (común)
- Sin firma de IA en commits ni en el PR. No toques los `.ckdb` sin commitear del árbol principal de ~/Yala (trabaja siempre en tu worktree; si el trabajo choca con ellos, para y avisa con `BLOQUEANTE:`). Todo texto en español neutro latinoamericano.
- Puedes usar un segundo simulador (Max: tope 2; Mini: 1) o el iPhone 14 por Device MCP; si el iPhone 14 está ocupado (candado de flota), sigue con otra cosa o con un simulador y nunca reintentes en bucle. Apaga y borra los simuladores que usaste.
- Pipeline serial en la Mini: limpia sims muertos y DerivedData de sesiones ya cerradas, build con `xcodebuild -jobs 2` sin simulador booteado, después arranca 1 simulador, corre las pruebas y apágalo. Nada de build con el simulador ya booteado ni de pruebas mientras compila. Un solo DerivedData de esta sesión, sin caché de compilación, borrado al cerrar, y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- Pruebas de interfaz: solo las que toca el cambio; la suite completa, una sola vez al final. Si una prueba falla 2 veces por timeout, anótala como inestable y sigue. Tope total de 30 min en pruebas de interfaz. Ninguna espera de más de 3 min sin escribir avance (qué corre y cuánto lleva). Antes de compilar mira la carga: si otra sesión compila con xcodebuild y la carga pasa los núcleos, espera en tramos cortos, no en paralelo.
- Toma el turno de merge con `turno_merge.py` antes de mergear o empujar al final.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Si creaste una clave o secreto en el Llavero, al cerrar va a 1Password (vault Yala); no lo dejes solo en el Llavero.
- Al cerrar deja la Mini limpia: apaga los simuladores que usaste, borra su data, quita el worktree y las cachés de XcodeBuildMCP si el PR ya entró.

## Cierre
Cierra sola con `/cerrar-total` cuando el trabajo esté completo y mergeado (o explicado por qué no). Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar» (cada uno con motivo o «Nada»). Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. Enlázalo en «Qué salió».

## Paso 0 — decisiones (resueltas en autónomo, bypass, modo nocturno)

Ficheros: los de `toca:` más `YalaTests/DevSeedFichaTests.swift` (una línea: el dato del presupuesto, autorizado por el punto 6 del encargo).

1. **Los cuatro hallazgos de la web.** Medido en el build (58 páginas, todos los idiomas): ninguna insignia, ninguna promesa Pro ni la frase de privacidad del archivo se pinta; solo viven en `translations.ts` y en el chunk del worker que usa `/invite` (que no lee esas claves). → Texto muerto: se borran las claves `pricingPro4-6`, `supportTrustBadge1-2`, el bloque `v3Priv*` y, por llevar las mismas promesas, `supportTopic4Text`, `v3ProDesc` y `faq7A` (ninguna se usa fuera de `translations.ts`).
2. **Vocabulario.** «tu cuenta en la nube» → «tu cuenta de Yala» y «Tú confirmas» → «Tú le das a Guardar» (en: «Yala account», «You tap Save») en `home.ts`, `help.ts`, `guides.ts`, `featuresNew.ts`. Fuera de `toca:` y sin tocar: `seo.ts`, `Layout.astro` (datos estructurados) y `public/llms.txt`, que se anotan en el cierre. Lo legal no se toca.
3. **Guía del aviso del banco.** Ya se llama y se describe así; no hay ningún «anuncio dentro de la app». Sin cambio.
4. **Borradores.** Cada borrador toma la subcategoría de su comercio (Restaurantes, Taxis y apps) con la primera por nombre de red; los demás fixtures de la Bandeja quedan como estaban.
5. **Presupuesto «Maia».** `realista` usa el nombre de la categoría de la app (`L10n.Category.pets`); el modo marketing sigue con el suyo. La clave `devseed.budgetPet` se queda en los `.strings` (fuera de `toca:`).
6. **Cuenta Principal en negativo.** Se mide con la regla del propio aviso; si sale negativa, la semilla sube el saldo inicial lo justo para cerrar en positivo, solo en los perfiles que salen en capturas.
7. **Novedades.** Cinco tarjetas en el orden pedido; `more` con icono `sparkles`; se borran del `.strings` las claves de las cuatro que salen si nada más las usa.
8. **Capturas de la web**: build local servido con Chrome headless (no hay preview publicado).
