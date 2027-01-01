# Cambiar el título y los textos restantes de la Bandeja
---
card: YAL-938
escrito: 2026-12-30
esfuerzo: medium
release: no
pruebas-ui: si
depende: Yala/bandeja-decisiones-yala-ia
toca: webapp/src/client/app/ConectaIA.tsx, webapp/src/client/i18n/areas/conecta-ia.ts, webapp/test/paridad3-bandeja/textos.test.ts, Yala/Resources/es.lproj/ConectaTuIA.strings, Yala/Resources/es-419.lproj/ConectaTuIA.strings, Yala/Resources/es-AR.lproj/ConectaTuIA.strings, Yala/Resources/es-ES.lproj/ConectaTuIA.strings, Yala/Resources/es.lproj/Localizable.strings, Yala/Resources/es-419.lproj/Localizable.strings, Yala/Resources/es-AR.lproj/Localizable.strings, Yala/Resources/es.lproj/MascotaBandeja.strings, Yala/Resources/es-419.lproj/MascotaBandeja.strings, Yala/Resources/es-AR.lproj/MascotaBandeja.strings, tickets/backlog/2026-12-30-bandeja-web-chip-avisos.md, tickets/backlog/new-record-drafts-banner-says-abrir-inbox.md
---

## Contexto

Segunda de dos piezas. La primera, `bandeja-decisiones-yala-ia` (YAL-937), guarda la marca «Sugerido por Yala IA» junto con el pendiente.

La sesión «Bandeja: varios a la vez, deshacer, aprendizaje, avisos y textos en la web» (YAL-877, PR https://github.com/jur211296/Yala/pull/1816, integrado en 2.4) cerró antes de que Jürgen contestara sus preguntas. El 30-dic-2026 a las 17:59 (hora de Lima; decisión 01MB4JVXKW2456CNGHPTRVVF4M) aprobó las cuatro recomendadas. No se vuelven a preguntar.

Ya está hecho y se mantiene: la web muestra solo la franja «Por vencer»; la pantalla se llama «Bandeja» en la app y en la web; el texto de la Bandeja vacía es el mismo en las dos y nombra el correo.

## Qué se pide

Al arrancar, revisa si algo ya está hecho y no lo repitas.

1. **Tarjeta «Conecta tu IA».** En la Bandeja vacía de la web, la tarjeta se titula hoy «Apunta desde tu IA» (`webapp/src/client/app/ConectaIA.tsx`, `webapp/src/client/i18n/areas/conecta-ia.ts`). Cámbiala a «Conecta tu IA» en las variantes de español correspondientes. Conserva los pasos para conectar Claude, ChatGPT o Grok. La prueba `webapp/test/paridad3-bandeja/textos.test.ts` exige que el título coincida con `Yala/Resources/*.lproj/ConectaTuIA.strings`: unifica también el título del iPhone en esos archivos de español («Conecta tu IA»; en Argentina, «Conectá tu IA», según el voseo que ya usa esa variante).
   - Si ya existe la pantalla de conexiones de la web (BAN-51, «Avisos, horas de silencio y tu IA conectada en la web»), agrega en la tarjeta o en su hoja un enlace a esa pantalla. Vuelve a comprobarlo después del rebase. Si todavía no existe, deja la tarjeta funcionando y anota en el PR que la tarjeta debe enlazarla cuando exista. No construyas esa pantalla ni la esperes.
2. **Textos restantes de la Bandeja.**
   - `inbox.openInbox` en `Yala/Resources/{es,es-419,es-AR}.lproj/Localizable.strings` dice «Abrir Inbox». Cámbialo a «Abrir Bandeja». Revisa en esos mismos archivos si quedan otros botones que llamen a esta pantalla «Inbox» o «Bandeja de Entrada» y unifícalos como «Bandeja». Cierra `tickets/backlog/new-record-drafts-banner-says-abrir-inbox.md` moviéndolo a `tickets/done/`. No cierres la card del tablero que agrupa otros textos, porque incluye otros cambios.
   - El globo informativo de la Gota en la Bandeja del iPhone, `mascotaBandeja.pestanas.bandeja.explicacion`, no nombra el correo. Agrégalo en `Yala/Resources/{es,es-419,es-AR}.lproj/MascotaBandeja.strings`, en coherencia con el texto de la Bandeja vacía.
3. **Registro de la decisión sobre avisos.** Actualiza `tickets/backlog/2026-12-30-bandeja-web-chip-avisos.md`: Jürgen decidió el 30-dic-2026 que, por ahora, la web muestra solo «Por vencer»; los avisos llegarán a la web más adelante y este ticket aparte queda para ese trabajo futuro, sin implementar ni encolar.

## Qué NO hay que tocar

- No subir los avisos a la nube ni cambiar datos guardados o datos enviados a una IA. No cambiar la sincronización de la primera pieza. No desplegar ni aplicar SQL en ningún entorno.
- Otros textos, datos reales de usuarios y `marketing/`. Este encargo no cambia qué datos recibe una IA ni qué se guarda en la nube.

## Cómo se sabe que está bien

- La Bandeja vacía de la web muestra la tarjeta «Conecta tu IA» con los pasos para Claude, ChatGPT o Grok, y enlaza a la pantalla de conexiones si existe. Los textos revisados usan «Bandeja» y el globo de la Gota nombra el correo. Las pruebas pasan.
- `npm run typecheck` y las pruebas de `webapp/` en verde, incluida una prueba del nuevo título. La app compila con los archivos de textos. `/verify` y `/gate`. Capturas de antes y después en `capturas/`.
- El PR lleva `Part of YAL-938`.

## Rama

Arranca sobre `origin/2.4`, sin esperar el CI ni el merge del PR de la primera pieza ni de otros PR. Justo antes de abrir tu PR, haz `git fetch` y un solo rebase sobre `origin/2.4`; después, compila y prueba una vez.

## Reglas de trabajo y entrega

- Antes de diseñar, usa Mobbin como referencia de diseño y mira ~/Claude/referencias-ui/README.md; usa lo que aplique como inspiración. En el PR cita las referencias usadas; no copies marcas ni pantallas. Todo texto nuevo va en español neutro latinoamericano y se traduce a los idiomas de Yala.
- Puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA conectado por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, revisa xcrun simctl list devices booted. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador, sin reintentar en bucle.
- Pruebas de interfaz: durante el trabajo corre solo las que toca el cambio; la suite completa, una sola vez al final. Dos timeouts significan prueba inestable: anótalo y sigue. Tope de 30 minutos antes de dejar un checkpoint o preguntar, según el modo. Ninguna espera de más de 3 minutos sin escribir avance. No compiles iOS en paralelo con otra sesión de la misma máquina si la carga pasa los núcleos.
- Pipeline de Yala: 1) limpiar simuladores muertos, DerivedData y cachés de XcodeBuildMCP de worktrees cerrados; 2) compilar con xcodebuild -jobs 2 sin simulador encendido; 3) encender 1 simulador; 4) pruebas; 5) apagar y limpiar ese simulador. No solapes compilación, simulador y pruebas de interfaz.
- Al cerrar, apaga los simuladores que usaste y borra sus datos, sin tocar los de otra sesión viva. Borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen. Si un borrado falla, dilo en el cierre.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Un solo PR a 2.4, en auto-merge. Commits y PR sin firma de IA: nada de Co-Authored-By ni de «Generated with». Si queda algo que realmente bloquee el encargo o el cierre, márcalo en «Necesita de ti» con el prefijo BLOQUEANTE:.
- No esperes el CI ni el merge de otros PR. Con el trabajo completo, deja el PR en auto-merge y cierra con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Solo español o los 16 idiomas?** → Los 16, en el título de la tarjeta y en el globo de la Gota.
Por qué: el encargo pide traducir todo texto nuevo, y el título ya existía traducido en la hoja que abre la tarjeta. Alternativa descartada: solo español, que dejaba el correo sin nombrar en España y en los otros 12 idiomas.

**D2 · ¿Enlace a la pantalla de conexiones?** → No todavía: en `2.4` no existe (va en el PR 1832, abierto). Queda anotado en el PR.
Por qué: el encargo pide no construirla ni esperarla.

**D3 · ¿Dónde se prueba?** → En `webapp/test/paridad3-bandeja/textos.test.ts`, que ya lee los textos de la app.
Por qué: un solo sitio fija las dos plataformas. Alternativa descartada: otra suite en Swift con lo mismo.

**D4 · `inbox.explainer` tampoco nombra el correo** → No se toca; se anota como encontrado.
Por qué: solo sale con la mascota apagada y el encargo no lo nombra («Otros textos», fuera).
