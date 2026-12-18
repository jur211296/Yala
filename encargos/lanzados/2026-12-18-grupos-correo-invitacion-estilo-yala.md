Yala
# Grupos: correo de invitación con estilo Yala (logo e identidad)
---
toca: gateway/src/groups/invitarPorCorreo/plantilla.ts, gateway/test/groups.invitarPorCorreo.test.ts, gateway/test/groups.invitarPorCorreo.plantilla.test.ts, tickets/done/2026-12-17-grupos-correo-invitacion-estilo-yala.md
cierre: cierra-sola
esfuerzo: medium
pruebas-ui: no
card: YAL-562
escrito: 2026-12-18
---

Fecha: 2026-12-17

Escrito: 2026-12-17 16:20 Lima, en el chat de Frank. Si lees esto más de 7 días después de esa fecha, revisa primero que lo descrito siga igual en origin/2.4 antes de construir.

Pedido de Jürgen del 17-dic, 16:14 Lima, en el chat de Frank (decisión t2452u), al ver el artifact del correo de invitación a Grupos: «el diseño del correo puede ser mas estilo yala? con el logo y todo». Hoy el correo se ve básico: la palabra «Yala» en texto morado sobre fondo gris y una tarjeta blanca con título, botón y pie.

## Contexto (lo que hay en origin/2.4)
- El correo lo arma `gateway/src/groups/invitarPorCorreo/plantilla.ts` (YAL-40, opción B, PR #1555): `componerCorreo()` devuelve asunto, texto plano y HTML en el idioma de quien invita (16 idiomas, tabla `TEXTOS`), y pasa los nombres por `nombreSeguro()`. El único enlace del correo es el de la invitación. Las pruebas están en `gateway/test/groups.invitarPorCorreo.test.ts`.
- HTML actual: fondo `#F4F4F6`, encabezado de texto «Yala» en `#5B5EE4`, tarjeta blanca con radio 20, botón píldora `#5B5EE4`, pie gris. Sin logo, sin modo oscuro.
- Activos de marca que YA están publicados (verificado 17-dic, responden 200):
  - `https://yala-app.pe/images/logo-light.png`: logotipo «yala» en índigo con la estrella cian y la raya rosa, PNG transparente de 1200×400 con mucho margen. Es el que va sobre fondo claro.
  - `https://yala-app.pe/images/logo.png`: el mismo logotipo en blanco, para fondo oscuro.
  - `https://yala-app.pe/icon-192.png` (ícono de la app) y `https://yala-app.pe/favicon.svg`. Además, en el repo: `Web/public/images/Yala_Assets_LIGHT/` y `Yala_Assets_DARK/` (Headers, OG-Image, íconos de la tienda).
- Paleta real: acento de la app `#6063F1` (claro) y `#585BEC` (oscuro), en `Yala/Resources/Assets.xcassets/AccentColor.colorset`; la web usa índigo `#818CF8`, cian `#00F3FF`, rosa `#FF5CA8`/`#FF0080` y violeta `#A78BFA` (`Web/src/styles/global.css`); fondo oscuro de la web `#0F172A`. Los tokens de la app están en `Yala/App/Theme/DesignTokens.swift` (solo para leer).

## Qué se pide
1. **Referencia en Mobbin (regla de diseño del 17-dic):** antes de tocar el HTML, mira en Mobbin correos de invitación y transaccionales limpios y modernos (invitaciones a grupos o espacios compartidos, apps de finanzas o de dividir gastos). Elige 2 o 3 referencias y adáptalas a la identidad real de Yala, sin copiarlas. Anota en el artifact cuáles usaste y qué tomaste de cada una.
2. **Rediseño del HTML en `plantilla.ts`** con estilo Yala:
   - Logo de Yala arriba como `<img>` PNG remoto de `yala-app.pe` con ancho y alto fijos, `alt="Yala"` y un respaldo limpio si el cliente bloquea imágenes (el alt con estilo de marca). Nada de SVG, ni inline ni remoto (Gmail no lo muestra), ni imágenes en base64.
   - Si hace falta un recorte del logo sin tanto margen, NO crees archivos nuevos en `Web/`: usa el PNG publicado con tamaño y recorte por estilo, o deja en «Necesita de ti» la propuesta de un recorte para que Dan lo publique.
   - Tarjetas, radios, botón principal y jerarquía como en la app (acento `#6063F1`), con un toque de los colores de la marca (cian/rosa) sin recargar. Botón con contraste AA.
   - Modo oscuro: `<meta name="color-scheme" content="light dark">` y `supported-color-schemes`, `@media (prefers-color-scheme: dark)` con el logo blanco cambiado por clase, y que el modo claro también se lea bien si Gmail o Outlook invierten colores.
   - Compatible con Gmail (web e iOS), Apple Mail y Outlook: maquetación con tablas y estilos en línea, ancho máximo ~480–560 px, fuentes del sistema, botón «a prueba de balas» (que funcione aunque Outlook ignore el radio).
   - Texto de vista previa (preheader) oculto con la primera frase del cuerpo, en cada idioma, tomado de los textos que ya existen (no inventes traducciones nuevas; si hace falta un texto nuevo, que sea neutro y está en los 16 idiomas).
   - Los 16 idiomas sin romper: títulos largos (alemán, francés) y japonés/chino deben verse bien; los nombres siguen pasando por `nombreSeguro()` y escapados.
   - El texto plano de respaldo sigue igual de completo (asunto, cuerpo, enlace, vencimiento y pie).
3. **Pruebas:** amplía `gateway/test/groups.invitarPorCorreo.test.ts` (o crea `gateway/test/groups.invitarPorCorreo.plantilla.test.ts`): el HTML lleva el logo PNG de `yala-app.pe` con alt, no lleva SVG ni base64, el único enlace clicable sigue siendo el de la invitación (el logo NO es enlace), hay bloque de modo oscuro, los 16 idiomas generan HTML con su título y botón, y los nombres raros siguen escapados.

## Qué NO hay que tocar
- La lógica de envío (`envio.ts`, `correos.ts`, `ruta.ts`), el tope diario, `config.ts`, `env.ts`, `index.ts`, `policy.ts`, `ratelimit.ts` y `gateway/wrangler.toml`.
- La app iOS (`Yala/`, `YalaTests/`, `YalaUITests/`), el flujo del enlace de invitación y la web (`Web/`).
- Los textos traducidos que ya existen, salvo para agregar el preheader si hace falta.
- Despliegues, cuentas de correo, proveedores y secretos: nada de eso desde la sesión. Lo hace Dan después.

## Cómo se sabe que está bien
- `npm test` y `tsc` del gateway en verde.
- El correo muestra el logo de Yala en claro y oscuro, con respaldo si las imágenes están bloqueadas; se ve bien en Gmail, Apple Mail y Outlook (simulado por el HTML) y en los 16 idiomas.
- El texto plano sigue completo y el único enlace es el de la invitación.

## Entrega
- **Artifact visual de Claude obligatorio** (nunca Markdown ni PDF como entregable): la vista previa del correo rediseñado al menos en español, inglés y japonés, cada uno en modo claro y en modo oscuro, más una vista con imágenes bloqueadas; las referencias de Mobbin usadas; y un antes → después frente al diseño actual. Es para que Jürgen lo vea antes de que Dan encienda el envío. El cierre lo enlaza.
- Capturas `capturas/antes.png` y `capturas/despues.png` del correo (render del HTML en un navegador sin cuenta), listadas en el cierre.

## Pruebas y dispositivos
- Es solo gateway: no compiles la app ni enciendas simuladores. Si igual necesitaras uno, tienes permiso para un segundo simulador o para el iPhone 14 de QA (con sus reglas: solo Debug-Dev, datos de prueba «PRUEBA-…» borrados al cerrar, nada en Compartido ni en grupos, no tocar datos reales, nunca el iPhone 18 Pro Max personal). No hace falta.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.

## Reglas de la sesión
- Nadie contesta preguntas: lo menor y reversible lo decides con la opción recomendada y lo anotas en «Decidido sin consultar».
- Lo que pueda gastar dinero (API de pago, créditos de uso, servicios con cobro, envío real de correos) NO se corre: se pregunta con `BLOQUEANTE:` en «Necesita de ti». No mandes ningún correo real.
- Nada se despliega desde la sesión.
- Si algo de este encargo contradice la card, un ticket o el código de 2.4, gana este encargo; anota la contradicción en el cierre.
- Haz un solo rebase sobre origin/2.4 al final, antes de abrir el PR, y toma el turno de merge con `turno_merge.py`. Nunca esperes el CI ni el merge de otro PR.
- Commits y PR sin firma de IA. PR a la rama 2.4 en auto-merge; la sesión cierra sin esperar el CI ni el merge. En el cuerpo del PR, `Part of YAL-562`.
- Al cerrar, crea `tickets/done/2026-12-17-grupos-correo-invitacion-estilo-yala.md` con qué se hizo, capturas, referencias de Mobbin y «Decidido sin consultar».
- El cierre lleva «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros. Fuera del toca solo ampliaciones puntuales, anotadas en el cierre y en el cuerpo del PR.
- Termina con /cerrar-total.

## Paso 0 — decisiones (resueltas en semi, sin consulta: todas menores y reversibles)

1. **Logo**: el PNG publicado `logo-light.png` / `logo.png` (1200×400) a 240×80, centrado. El logotipo está centrado en el lienzo, así que el margen hace de aire y no hace falta recorte nuevo ni pedírselo a Dan.
2. **Modo oscuro**: dos `<img>` con clase; el oscuro va oculto en línea y lo muestran `prefers-color-scheme` y `[data-ogsc]`. Gmail no lee la media: se queda con el logo índigo, que se lee también si invierte colores.
3. **Toque de marca**: franja superior de la tarjeta en degradado cian → índigo → rosa (color del logotipo), con `bgcolor` índigo de respaldo para Outlook. Sin ilustraciones ni más color.
4. **Insignia del grupo**: cuadrado redondeado con la inicial del grupo (como la fila de la app), con `Intl.Segmenter` para no partir un emoji. No añade texto traducible.
5. **Maquetación centrada** (logo, insignia, título, botón), como las referencias; `text-wrap:balance` en el título para japonés y alemán.
6. **Preheader**: el `cuerpo` que ya existe en los 16 idiomas. Ningún texto nuevo.
7. **Botón**: celda con fondo `#6063F1` (blanco encima 4,61:1, AA) + `v:roundrect` para Outlook de escritorio. El único `href` del correo sigue siendo la invitación (dos apariciones: VML y `<a>`, excluyentes por comentario condicional).
8. **Pruebas** en fichero nuevo `gateway/test/groups.invitarPorCorreo.plantilla.test.ts`; el test viejo no se toca.
9. **Capturas**: Chrome headless de la Max a 600 px; `--force-dark-mode` para el oscuro, imágenes bloqueadas con `--blink-settings=imagesEnabled=false`.
