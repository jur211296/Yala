marketing
# Piezas de la semana 12 de marketing de Yala
---
card: YAL-967
escrito: 2027-01-01
toca: ~/Claude/marketing/biblioteca/semana-12/01-tope-de-enero/, ~/Claude/marketing/biblioteca/semana-12/02-campana-escolar/, ~/Claude/marketing/biblioteca/semana-12/03-cinco-habitos/, ~/Claude/marketing/biblioteca/semana-12/04-delivery/, ~/Claude/marketing/biblioteca/semana-12/05-gastos-de-la-casa/, ~/Claude/marketing/biblioteca/semana-12/06-casa-de-playa/, ~/Claude/marketing/biblioteca/semana-12/07-cap-10-como-vas-con-tu-mes/, ~/Claude/marketing/biblioteca/semana-12/_pantallas/, ~/Claude/marketing/biblioteca/semana-12/paso-0.md, ~/Claude/marketing/biblioteca/semana-12/PARA-LOLA-semana-12.md, ~/Claude/marketing/biblioteca/INDICE.md
esfuerzo: medium
cierre: cierra-sola
pruebas-ui: no
---

## Contexto
Pedido único de Lola aprobado por Jürgen el viernes 1-ene-2027 a las 10:33–10:34 (Lima) en el chat de Lola. Una sola sesión produce las 7 piezas nuevas del lunes 4 al domingo 10 de enero de 2027. La primera pieza sale el lunes 4 a las 12:30 (Lima); produce primero la del lunes. Modelo de estilo y entrega: ~/Claude/marketing/biblioteca/semana-11/ y su PARA-LOLA-semana-11.md en la Max.

## Qué se pide
### Reglas obligatorias
1. **Enfoque editorial fijo (Jürgen 25-dic)**: acciones básicas, simples y valiosas del día a día, no listas de funciones. Lenguaje claro y cotidiano en español neutro latinoamericano. Cero palabras internas de la app en titulares, guiones y captions (nada de «Bandeja», «Pagos planificados», «Presupuestos», «Compartido» ni «Yala IA» como etiqueta): describir la acción («ponerle un tope al mes», «dividir los gastos del grupo», «tus pagos fijos», «preguntarle a tus cuentas»). Evitar cierres vacíos. Nada de Yape ni Plin en las imágenes. Dividir gastos en grupo es **Free**: sin sello Pro ni «ahora gratis». Usar «dinero», no «plata» (BRAND-VOICE).
2. **Versión y pantallas**: capturas de **Yala 2.3.1** (tag `v2.3.1`; la 2.4 no ha salido), semilla de marketing, sin datos reales, modo oscuro, navy con estrellitas, palabra clave en índigo sólido, cero degradados en texto. Verificar en `FeatureGateService.swift` si cada función es Free o Pro y decirlo en el PARA-LOLA; validar nombres en `es-419.lproj`.
3. **Mobbin**: consultarlo como referencia visual antes de diseñar estáticas, carruseles y encuadres.
4. **Reels estilo Kesef/Gon**: abrir con un dolor concreto y mostrar el logo después; textos de 2–3 palabras con la palabra clave en color de marca; tarjetas de gasto saliendo del teléfono; una idea por bloque (título corto + línea de apoyo); cierre con chips + placa «Tus finanzas, sin esfuerzo.» e insignia del App Store.
5. **Portadas con zona segura (nuevo, lección del 30 y 31-dic)**: en la cuadrícula del perfil, la portada 9:16 cortó el logo y dejó el titular pegado arriba. Las portadas 3:4 y 9:16 llevan titular y logo dentro de la zona central (la que se ve completa en la cuadrícula 3:4 de IG). Portadas variadas entre sí para que la grilla no se vea repetitiva.
6. **Formatos** (en `~/Claude/marketing/biblioteca/semana-12/` en la Max, y actualizar `INDICE.md`): estáticas 1080×1350 y X 1600×900; carruseles 6 IG (1080×1350) y 4 X (1600×900); reels 1080×1920 y X 1600×900, 15–25 s (cap. 10 de 20 s), mudos + versión `con-audio/` (voz ElevenLabs `gePzt50ZNIzsH3pmvJB6`, `eleven_v4`, stability 0.5, similarity 0.8, style 0, speaker boost, speed 0.95; música Pop Track 03), portadas 3x4 y 9x16. Captions IG/Threads (máx. 2 emojis, «Link en la bio») y un solo post de X en español (respuesta: «Yala en el App Store: https://apps.apple.com/app/id6758253109»). `PARA-LOLA-semana-12.md` con rutas, captions y lo verificado.
7. **Entregable de revisión**: artifact visual / galería de Claude con las 7 piezas para que Jürgen las apruebe antes de publicar (nunca Markdown ni PDF como entregable).

### Las 7 piezas nuevas
1. **Lun 4 · 12:30 · Reel «Ponle un tope a enero»** (`01-tope-de-enero/`): vuelves a la rutina y no quieres repetir diciembre. Eliges cuánto quieres gastar este mes y, a medida que pagas, ves cuánto llevas y cuánto te queda del tope, sin sumar a mano. (Tope gratis hasta 3 activos; enseñar uno solo.)
2. **Mar 5 · 19:30 · Estática «Campaña escolar sin sustos»** (`02-campana-escolar/`): útiles, uniformes y matrícula llegan todos juntos. Tenerlos a la vista antes de que lleguen (pagos que vienen) y ponerles un tope. Sin marcas de tiendas.
3. **Mié 6 · 12:30 · Carrusel «5 hábitos simples para tu dinero en 2027»** (6 IG / 4 X · `03-cinco-habitos/`): portada + 5 hábitos en lenguaje común, cada uno con su pantalla: anota apenas pagas (se anota solo con el correo del banco o Apple Pay), ponle un tope al mes, mira lo que se viene, divide sin incomodar y revisa 2 minutos cada domingo. En X, 4 láminas.
4. **Jue 7 · 12:30 · Reel «¿Cuánto se te va en delivery?»** (`04-delivery/`): dolor concreto («solo fue un pedido…»); en segundos ves cuánto se fue este mes en delivery y en qué otras categorías, sin planillas.
5. **Vie 8 · 12:30 · Estática «Los gastos de la casa, claros entre dos»** (`05-gastos-de-la-casa/`): alquiler, luz e internet con tu pareja o con quien vives; cada uno ve cuánto le toca y quién ya pagó. Free.
6. **Sáb 9 · 12:30 · Reel «La casa de playa entre amigos, sin sacar cuentas»** (`06-casa-de-playa/`): verano en Perú; el grupo anota la casa, la comida y la gasolina y cada uno ve cuánto le toca, sin el Excel del lunes. Free, sin sello Pro. Grupo de ejemplo con saldos que cuadren.
7. **Dom 10 · 12:30 · Serie «Yala en 20 segundos» · cap. 10 «¿Cómo vas con tu mes?»** (`07-cap-10-como-vas-con-tu-mes/`): 20 s, ritmo Kesef/Gon; en un vistazo, cuánto llevas gastado en enero, cómo vas con tu tope y qué cobros vienen esta semana.

### Repeticiones de la semana (ya en la biblioteca, no se producen)
Widget (lun 4 19:30), «Lo dices y ya está anotado» (mar 5 12:30), «Tu IA para tus finanzas» (mié 6 19:30), carrusel «Te ayuda con todo» (jue 7 19:30), «Conecta Yala a Claude» (vie 8 19:30), «Comparte tu Yape» Kesef (sáb 9 19:30) y «Reenvíalo. Queda anotado.» (dom 10 19:30).


### Cómo trabajar
- Antes de diseñar, mira `~/Claude/referencias-ui/README.md` y usa lo que aplique como inspiración (no copies marcas ni pantallas). Consulta Mobbin como referencia visual.
- La entrega final vive en la Max, en ~/Claude/marketing/biblioteca/semana-12/ (fuera del repo), con una carpeta por pieza y PARA-LOLA-semana-12.md; actualiza ~/Claude/marketing/biblioteca/INDICE.md. Si corres en la Mini, trabaja en local y copia todo a la Max; verifica que esté en la Max antes de cerrar.
- Revisa visualmente cada imagen, video y portada. Comprueba cada portada 3:4 y 9:16 simulando el recorte 3:4 de la cuadrícula del perfil de Instagram: el titular y el logo deben verse completos.
- Capturas de Yala 2.3.1 (tag v2.3.1) con la semilla de marketing o la cuenta de prueba de Yala Dev. Puedes usar simuladores o el iPhone 14 conectado por DeviceMCP. En la Max puedes usar un segundo simulador si lo necesitas, además del de otra sesión; el tope en la Max es 2. En la Mini, uno solo. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador, sin reintentar en bucle.
- Si compilas iOS: 1) limpia solo simuladores muertos, DerivedData y cachés de XcodeBuildMCP de sesiones cerradas; 2) compila con xcodebuild -jobs 2 y un DerivedData propio, sin simulador encendido; 3) enciende un simulador; 4) toma las capturas; 5) apaga y limpia tus simuladores. No superpongas compilación, simulador y pruebas.
- Trabaja sobre la rama base (origin/2.4), sin esperar CI ni merge de otros PR. Solo si haces commits, antes de abrir el PR haz un git fetch y un único rebase sobre esa rama base; abre el PR con auto-merge y Part of YAL-967, sin esperar CI ni merge.
- Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto. La galería muestra las 7 piezas para que Jürgen las apruebe antes de publicar. PARA-LOLA-semana-12.md es solo el documento de trabajo para Lola e incluye el enlace de la galería.

## Qué NO hay que tocar
- No publiques ni programes nada en redes; Lola publica después de la aprobación de Jürgen.
- No produzcas las repeticiones de la semana ni modifiques piezas de semanas anteriores.
- No cambies el código de la app, la ficha del App Store ni otras cards.
- No uses datos reales ni el teléfono personal de Jürgen.

## Cómo se sabe que está bien
- Las 7 piezas están en ~/Claude/marketing/biblioteca/semana-12/ de la Max, con todos los formatos y las versiones mudas y con audio de cada reel.
- PARA-LOLA-semana-12.md tiene rutas, fechas, captions, posts de X y lo verificado en el tag v2.3.1 sobre Free o Pro en FeatureGateService.swift; INDICE.md está actualizado.
- Todas las portadas 3:4 y 9:16 mantienen titular y logo en la zona central y son distintas entre sí.
- La galería visual de Claude reúne las 7 piezas y su enlace queda en el cierre.

## Cierre
Apaga y limpia los simuladores que usaste. Borra el DerivedData propio y las cachés de XcodeBuildMCP de worktrees cerrados; si el borrado falla, indícalo. No toques recursos de otras sesiones vivas. Al terminar, cierra la card YAL-967 con el enlace de la galería y termina con /cerrar-total, sin esperar la aprobación de Jürgen.

