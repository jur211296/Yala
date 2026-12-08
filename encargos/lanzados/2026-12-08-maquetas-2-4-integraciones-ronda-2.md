Yala
# Maquetas 2.4 · Integraciones, segunda ronda: avisos de apps, correos de cualquier remitente y pasos exactos
---
toca: docs/propuestas/integraciones-2-4/, tickets/backlog/2026-12-07-maquetas-integraciones-2-4.md, tickets/done/2026-12-08-maquetas-integraciones-2-4-ronda-2.md
esfuerzo: high
cierre: cierra-sola
card: tablero-maquetas-2-4-integraciones-segunda-ronda-7a0t
---

Pedido de Jürgen (8-dic, t2316u, 06:30 Lima): su respuesta a la primera ronda de maquetas de Integraciones. La idea base le gusta, pero varias cosas no lo convencen y pidió **una segunda ronda fiel a lo que dijo**. **Sigue siendo una sesión de diseño: no se construye nada en la app.** No se toca código de Yala; solo documentos de propuesta, los tickets y las capturas.

Card que cubre (enlázala al PR; ver «Cierre»): `tablero-maquetas-2-4-integraciones-segunda-ronda-7a0t`.
Relacionadas (léelas con `tablero ver <id>`; no las muevas): `tablero-maquetas-2-4-integraciones-una-sola-pagi-21ae` (la ronda 1, que esta ronda reemplaza) y `tablero-integraciones-2-4-construir-la-pagina-y-m77n` (el ticket de construir; **espera a esta ronda**).

## Lo que ya existe (ronda 1, ya en `origin/2.4`)
- Encargo de la ronda 1: `~/Claude/entregas/2026-12-07-maquetas-2-4/maquetas-2-4-integraciones.md` (en la Mini; si corres en la Max: `ssh mini cat <ruta>`). Léelo entero: define el pedido original, las fuentes y los límites.
- Fuente del artifact de la ronda 1: `docs/propuestas/integraciones-2-4/index.html` (artifact https://claude.ai/artifact/XR7b6YebrMuEVeZXCk6x9Y, PR #1379). Partes de ahí: **reutiliza sus pantallas, su estilo visual y sus estados**, y cambia solo lo que pide este encargo. No rehagas lo que Jürgen no tocó.
- Ticket de implementación de la ronda 1: `tickets/backlog/2026-12-07-maquetas-integraciones-2-4.md` (recomendación A1). Esta ronda lo **reescribe** al final.
- Referencias: `docs/propuestas/integraciones-2-4/referencias/` en el repo y, en la Mini, `~/Claude/entregas/2026-12-08-maquetas-2-4-ronda-2/referencias-integraciones/` (copia de las de la ronda 1): `kesef-integraciones.jpg`, `kesef-aviso-reloj.jpg` y las seis `yala-hoy-*.png` del teléfono de Jürgen. Si corres en la Max: `scp -r mini:Claude/entregas/2026-12-08-maquetas-2-4-ronda-2/referencias-integraciones .`. Ojo: en Perú los bancos no ofrecen conexión directa; las fuentes de Yala siguen siendo avisos, correo, Apple Pay, Atajos e IA. No propongas una conexión directa con bancos.

## Lo que pidió Jürgen (sus palabras, apenas parafraseadas). Cada punto se cumple tal cual; no lo reinterpretes
1. **La idea base está bien, pero necesita una segunda ronda fiel.** Todo lo que no se menciona abajo se queda como en la ronda 1.
2. **«Avisos del banco» pasa a ser «Avisos de apps».** No siempre es un banco: Yape, Mercado Pago, etc. Elegir el banco no cambia NADA; solo importa elegir de qué app leer el aviso. El mensaje debe ser claro: *Yala lee tu pantalla cada vez que llega una notificación de esa app, la interpreta y, si hay un registro, lo guarda.* (Esa es la idea; la redacción final se ajusta a la voz de marca y a lo que la app hace de verdad, ver «Qué verificar».)
3. **«Correos del banco» pasa a ser general.** Alguien puede querer leer los correos de Rappi o de Uber directamente. Conectas y rediriges los correos **de cualquier remitente**; Yala los lee y, si encuentra un gasto ya realizado, lo deja en tu Bandeja.
4. **PALABRAS SIMPLES, SIEMPRE.** Nada de palabras complejas ni de palabras que alguien solo conoce por usar Yala (¿y si es nuevo?). Lenguaje simple y claro.
5. **Quitar los interruptores de la lista.** Todas las filas llevan **chevrón** (>) para que la navegación sea clara, y un **chip de estado**: «Conectado», «1 app», «2 apps», «Leyendo 3 correos», etc. Las integraciones con IA, una vez configuradas, **podrían** ser interruptores, pero a Jürgen le preocupa la navegación: lo más probable es que también lleven chip y chevrón, y que **dentro** haya un interruptor para prender o apagar. Foco total en una UX clara e intuitiva.
6. **Dentro del «?», una explicación breve y clara de cada integración.**
7. **Los pasos tienen que ser claros y fáciles de recorrer:** poder volver y avanzar. Dar todo lo que Yala pueda facilitar: **enlaces (URL), atajos ya creados, lectura de códigos, etc.** **Pasos EXACTOS, SIEMPRE, lo más precisos posible.**
8. **Botón a la guía de la web** «si tienes problemas». La web ya tiene una guía detallada con PDF (ver «La guía de la web»).
9. **La palabra «Trabe» no le gusta** (en la ronda 1 salía en el botón «Me trabé» y en textos parecidos). Revisa **todo** el texto de la maqueta contra la voz de marca (ver «Voz de marca»), no solo esa palabra.

## Qué se pide (sigue siendo maqueta; entrega visual)
**Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto.**

Un artifact interactivo **nuevo** (la ronda 1 se queda como está para poder compararla), usable en el iPhone de Jürgen y en el escritorio, fiel al estilo actual de la app, con:
1. **Antes y después.** Para cada pantalla que cambia: cómo era en la ronda 1 (o en la app de hoy) y cómo queda. Lo que Jürgen no tocó se marca como «sin cambios».
2. **La página Integraciones, rehecha según los puntos 2, 3, 4, 5 y 6:** filas con ícono, nombre, chip de estado y chevrón, sin interruptores en la lista. Estados de cada chip con datos realistas de Perú en soles (S/); ningún dato real de nadie. Claro y oscuro.
3. **El «?»**: una hoja corta con la explicación breve de cada integración (Avisos de apps, Apple Pay, Correos, Siri y Atajos, Claude, ChatGPT, Grok o las que existan hoy). Una variante que explique por integración y otra que sea una sola hoja con secciones, para elegir.
4. **El detalle de cada integración** (lo que abre el chevrón): estado, lo que Yala hace, el interruptor para pausar o apagar **dentro** (donde sea posible), y cómo se vuelve a la guía. Debe verse claro cómo se entra, cómo se vuelve y dónde está cada cosa. Si la navegación tiene alternativas razonables, preséntalas como variantes (por ejemplo: la lista abre una pantalla de detalle que a su vez abre la guía, o la lista abre la guía directo la primera vez), no decidas tú.
5. **Las guías de conexión de todas las integraciones, con un solo patrón:** un paso por pantalla, **«Atrás» y «Siguiente»** siempre visibles, indicador de avance, poder saltar a un paso ya hecho, y salir y volver donde se quedó. Parte del estilo que Jürgen aceptó en la ronda 1 (la recomendada A1 y lo que él haya marcado en «Elegir» de esa ronda, si lo hay; si no hay elección, usa A1 y dilo). Cada guía con **pasos exactos**: el nombre exacto de cada botón y menú como sale en iOS, en español, y en qué app está.
6. **Todo lo que Yala pueda dejar listo para la persona, por integración**, por ejemplo: botones que copian la dirección o el texto exacto, enlaces que abren la app o la página correcta, un atajo ya creado que se instala con un toque, un código QR para abrir en la computadora el paso que se hace allá, la lectura del código de confirmación que manda Gmail (hoy Yala lo muestra para pegarlo). **Para cada facilidad marca si es posible hoy, si pide trabajo de servidor o de Apple, o si no se puede**, con el archivo o el sistema que lo demuestra. Lo que no se pueda, no se dibuja como si existiera. Si algo es dudoso, déjalo como opción con su costo.
7. **El botón «¿Tienes problemas?» que lleva a la guía de la web**, en cada guía y, si aplica, en el detalle de cada integración. Ver «La guía de la web».
8. **Los textos, uno por uno, revisados contra la voz de marca**, en una tabla dentro del artifact: texto de la ronda 1, texto nuevo y por qué (qué regla de la voz de marca cumple). Incluye una lista de «palabras que solo conoce quien usa Yala» (por ejemplo Bandeja, borrador, conector, registro, Pro, atajo) con una opción en palabras simples para cada una o una explicación corta la primera vez que aparece. **No elijas por Jürgen:** deja las opciones en «Elegir».
9. **Sección «Elegir»**, al final del artifact, con **cada decisión abierta y sus opciones**, guardada en la base del artifact (colección `decisiones`, un documento por tema, con `opcion` y `nota`, como en las maquetas anteriores; ver `docs/propuestas/deudas-directas-con-personas/NOTA.md`). Con tu recomendación y su razón en cada una. Incluye al menos: cómo se navega de la fila a la guía; dónde vive el interruptor de cada integración; cómo se llaman las filas y los chips; palabras que solo conoce quien usa Yala; qué facilidades de la lista del punto 6 se construyen primero; y lo que haga falta de la guía de la web.
10. **El ticket de implementación reescrito** en `tickets/backlog/2026-12-07-maquetas-integraciones-2-4.md` con el diseño recomendado de esta ronda (sustituye a lo de la ronda 1 y dice que lo sustituye), criterios de aceptación, pruebas previstas y qué pide a servidor (lo despliega Dan). Y una nota de cierre de la ronda en `tickets/done/2026-12-08-maquetas-integraciones-2-4-ronda-2.md`. La card del ticket de construir (`tablero-integraciones-2-4-construir-la-pagina-y-m77n`) lleva un comentario con el link del artifact nuevo y dice que espera la elección de Jürgen.

La fuente del artifact vive en `docs/propuestas/integraciones-2-4/` (por ejemplo `ronda-2/index.html` con sus capturas y referencias dentro de esa carpeta; no borres ni cambies la ronda 1). Nada de Markdown como entregable: si hace falta una nota, va dentro del artifact.

## Qué verificar (no inventes: lo que no puedas comprobar, queda como opción o como «sin verificar»)
- **Avisos de apps:** en `Yala/App/Views/Settings/AtajoBanco/` y `Yala/App/Logic/AtajoBanco/` (en especial `BankNoticeBankView.swift`, `BankNoticeChoiceLogic.swift`, `BankNoticeStatus.swift`) mira **si elegir el banco cambia algo hoy** (el parámetro «Banco» de la acción de Atajos). Jürgen dice que no cambia nada. Si en el código sí cambia algo (cómo se lee el texto, a qué cuenta va), **dilo en «Elegir» con las opciones** en vez de quitarlo en silencio. Verifica también que la frase «Yala lee tu pantalla…» sea cierta: lo que Yala recibe es el texto de la notificación que Atajos le pasa. Si «pantalla» no es exacto, propón una redacción exacta y simple, y deja las dos en «Elegir».
- **Correos de cualquier remitente:** en `BankEmailForwardingView.swift`, `Yala/App/Services/BankEmailDraftService.swift` y lo que se pueda ver del servidor de correo en el repo. Verifica si hoy Yala lee correos de **cualquier** remitente o solo de bancos conocidos, y qué pasa con un correo de Rappi o Uber. Si hoy solo funciona con bancos, la maqueta lo dice en el ticket (qué falta, si pide servidor) y la guía no promete lo que no existe.
- **Guías de hoy:** `ApplePayAutomationGuideView.swift`, `SiriShortcutsView.swift`, `ConectaTuIA/ConectaTuIAGuide.swift` y los pasos de las guías de la web (`Web/src/content/guides.ts`, que ya describe pasos exactos con los nombres de botones). Úsalos como base de los pasos exactos y contrástalos con la pantalla real en el simulador cuando se pueda. Un paso que no pudiste ver en una pantalla real se marca «sin verificar en un iPhone».
- **Facilidades (punto 6):** verifica lo que es posible con las reglas de iOS: enlaces que abren Atajos o Ajustes, instalar un atajo ya creado (enlace de iCloud o archivo), qué se puede leer de un código o de un QR, y qué pide Apple o el servidor. Dilo por facilidad con su costo (S/M/L).
- **Interruptor dentro del detalle:** qué se puede pausar desde Yala y qué no, por integración (ya hay un análisis en el ticket de la ronda 1; revísalo y no lo repitas si sigue valiendo).

## La guía de la web
La web de Yala ya tiene las guías paso a paso, con video y PDF. Están en el repo, en `Web/` (`Web/src/content/guides.ts`, `Web/src/pages/guias/`, `Web/public/guias/*.pdf`), en las ramas `2.3.1` y `2.4`. **Todavía no están publicadas** (hoy `https://yala-app.pe/guias/` da 404): saldrán con la release, y así lo quiere Jürgen («si aún no está en main, igual, ya entrará con el release»). Usa estas direcciones en la maqueta:
- Índice: `https://yala-app.pe/guias/`
- Aviso del banco (Avisos de apps): `https://yala-app.pe/guias/aviso-del-banco/` · PDF `https://yala-app.pe/guias/aviso-del-banco-es.pdf`
- Apple Pay: `https://yala-app.pe/guias/apple-pay/` · PDF `https://yala-app.pe/guias/apple-pay-es.pdf`
- Correo del banco (Correos): `https://yala-app.pe/guias/correo-del-banco/` · PDF `https://yala-app.pe/guias/correo-del-banco-es.pdf`
- Conecta tu IA: `https://yala-app.pe/guias/conecta-tu-ia/` · PDF `https://yala-app.pe/guias/conecta-tu-ia-es.pdf`
- Siri y Atajos: **no tiene guía en la web hoy.** Déjalo como opción en «Elegir» (el botón lleva al índice, o se pide una guía nueva).
Antes de escribir los enlaces, confirma las rutas y los nombres de archivo en `Web/src/pages/guias/[slug].astro` y `Web/public/guias/`. Anota en «Elegir» que, al renombrar las integraciones («Avisos de apps», «Correos»), los títulos y las direcciones de esas guías de la web quedan con el nombre viejo («Aviso del banco», «Correo del banco»): hay que decidir si se renombran. **No toques `Web/`**: está fuera de este encargo.

## Voz de marca
La referencia obligatoria es `docs/planning/BRAND-VOICE.md` (lenguaje de marca de Yala; «es obligatorio consultarlo antes de escribir cualquier texto visible al usuario»). Úsalo completo, con atención a: §1 y §2.1 (cercano, «tú», conversacional), §2.2 (conceptos técnicos con explicación breve la primera vez), §2.3 (español neutro), §2.4 (nunca regañar), §4.4 (errores), §7 y `docs/glosario.md` (cómo se nombra cada cosa; consulta con `grep -i <término>`, no entero), **§8 (frases prohibidas: «Debes» / «Tienes que», «Es fácil» / «Es simple», «Transacción», y «movimiento» para lo que la persona apunta, que es un «registro»)** y §10 (la lista de comprobación del texto nuevo). Cita la sección que respalda cada cambio de texto en la tabla del punto 8. Si una regla de la voz de marca choca con lo que dijo Jürgen (por ejemplo, «movimiento» frente a «registro de gasto»), **gana lo que dijo Jürgen y el choque va a «Elegir»**.

## Qué NO hay que tocar
- No se toca código de la app, ni `Web/`, ni los archivos `.strings`, ni nada fuera del `toca:`. Si algo necesario queda fuera, avisa con `BLOQUEANTE:` y di qué archivo es.
- No se borra ni se cambia la ronda 1 (`docs/propuestas/integraciones-2-4/index.html` y sus imágenes).
- Ningún despliegue (CloudKit, Supabase, Worker, gateway): eso lo hace Dan.
- **No inventes decisiones.** Donde algo no esté claro, deja opciones en «Elegir» con tu recomendación; no lo des por resuelto.

## Cómo trabajar
- Base: la rama `2.4`. Worktree propio desde `origin/2.4` y PR contra `2.4`. Al terminar, deja el PR en cola de auto-merge y cierra sin esperar al CI. Commits y PR van **sin firma de IA**.
- Simuladores permitidos (límite: 2 en la Max, 1 en la Mini). Pipeline serial en la Mini: limpiar, build con `xcodebuild -jobs 2` sin simulador encendido, encender uno, capturar y apagarlo. Al lanzar y al cerrar, borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen, sin preguntar. Apaga los simuladores que abriste.
- Pruebas solo en Yala Dev con cuentas de staging (`test@yala-app.pe`). No pidas la contraseña y no la busques.
- **iPhone 14 (si lo usas):** tiene la cuenta REAL de Jürgen con TestFlight. No modifiques ni borres datos existentes. Cualquier dato de prueba se llama `PRUEBA-…`, se borra antes de cerrar y se lista en el cierre. Nunca crees nada en Compartido ni en grupos. Nunca cierres sesión, fuerces una restauración ni desinstales o reinstales TestFlight, y no lo actualices. No conectes ni desconectes integraciones reales en él (ni Atajos, ni correo, ni IA): para capturar basta mirar pantallas sin crear datos. Si está ocupado, usa el simulador; no reintentes en bucle.
- El iPhone 18 Pro Max personal de Jürgen **no se usa nunca**.
- Si la sesión creara algún secreto en el Llavero, pasa a 1Password antes de cerrar (no se espera ninguno).
- PREGUNTAR, NO SALTAR: si algo vital te bloquea, pregunta o deja checkpoint según el modo. Lo menor y reversible lo decides con la opción recomendada y lo anotas. Las preguntas de diseño no son vitales: van a «Elegir».

## Cierre
- Informe de cierre como artifact visual de Claude, en lenguaje de usuario, con el link del artifact de las propuestas. Secciones **«Saltado o asumido sin preguntar»** y **«Decidido sin consultar»**, cada una con motivo o «Nada».
- La card de arriba pasa a «in qa» a nombre de Jürgen, con un comentario con el link del artifact: él decide al revisar. No la pases a done. En la card del ticket de construir, un comentario con el mismo link.
- Termina con `/cerrar-total`.

## Paso 0 — decisiones (resueltas en autónomo, modo semi)

Ficheros: `docs/propuestas/integraciones-2-4/ronda-2/index.html` (+ `img/`, nuevo), `tickets/backlog/2026-12-07-maquetas-integraciones-2-4.md` (reescrito), `tickets/done/2026-12-08-maquetas-integraciones-2-4-ronda-2.md` (nuevo). La ronda 1 no se toca.

1. **Base y PR**: `origin/2.4` existe y la rama nace de ella (HEAD = origin/2.4); PR contra `2.4`, como dice el encargo.
2. **Punto de partida**: la ronda 1 no tiene ninguna elección guardada (colección `decisiones` vacía) → se parte de A1 y se dice.
3. **Banco**: el código SÍ usa el banco (estado y pausa por banco, cuenta por defecto, etiqueta de la Bandeja, medio de pago, orden de reglas) → la maqueta pide elegir la app, y la alternativa va a «Elegir».
4. **«pantalla» y «lo guarda»**: no son exactos (texto de la notificación; deja en la Bandeja) → maqueta con la redacción exacta, la literal de Jürgen en «Elegir».
5. **Correos de cualquier remitente**: el servidor no filtra, pero su prompt habla de bancos → guía general, el ticket pide ajustar el prompt (servidor, Dan).
6. **Navegación, interruptor, «?»**: variantes tocables en el probador, recomendación en «Elegir».
7. **Simulador**: no se usa (pantallas de Atajos y Ajustes no son de Yala); se mira el iPhone 14 en solo lectura, sin crear nada.
8. **Antes y después**: la ronda 1 se redibuja fija al lado (mismo código visual) en vez de capturas.
