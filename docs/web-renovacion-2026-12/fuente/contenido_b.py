"""Secciones 7 a 12: privacidad, ayuda, navegación y pie, invitación, páginas por función, Yala web y cierre."""
from piezas import *  # noqa: F401,F403
from contenido_a import alt, NAV_HOY, NAV_A, SALDOS, _paso

# ───────────────────────── 7 · Privacidad y confianza
_nunca = ('<div class="row">' + "".join(f'<span class="chip">{ic("x", 13)}{t}</span>' for t in
          ["No nos conectamos a tu banco", "No entramos a tu correo", "No vendemos tus datos", "Sin publicidad"]) + '</div>')
_priv_a = (
    '<span class="k">Privacidad</span><div class="d h2">Tú eliges dónde viven tus datos.</div><div class="g g2">'
    '<div class="panel surf col"><span class="bi">' + ic("lock", 20) + '</span><div class="h3">En tu iCloud privado</div>'
    '<p class="s">Viven en tu iPhone y se sincronizan por tu iCloud. No creas una cuenta de Yala y nosotros no podemos leerlos.</p></div>'
    '<div class="panel surf col"><span class="bi">' + ic("cloud", 20) + '</span><div class="h3">En tu cuenta en la nube</div>'
    '<p class="s">Entras con Apple o con Google y se guardan en los servidores de Yala, para usarlos desde cualquier '
    'dispositivo. El correo del banco y Tu IA funcionan con ella.</p></div></div>'
    + _nunca + '<p class="s">Puedes cambiar de uno a otro cuando quieras. Qué sale de tu teléfono con cada función está en la '
    '<u>Política de Privacidad</u>, sin letra pequeña.</p>')

_sale = [("Compartido", "Lo que apuntas en un grupo o con una persona", "Al usarlo"),
         ("Yala IA, voz y foto", "Tu pregunta, el audio o la imagen", "Solo si lo activas; te lo decimos antes"),
         ("Correo del banco", "Los avisos que tú reenvías", "Solo si lo activas"),
         ("Tu IA", "Lo que tu asistente pide para responderte", "Solo si lo conectas"),
         ("Tipos de cambio", "Códigos de divisa y fechas, nunca montos", "Siempre"),
         ("Analítica mínima", "Un ping diario, sin tus datos", "Siempre")]
_priv_b = (
    '<span class="k">Privacidad</span><div class="d h2">Qué sale de tu teléfono, y cuándo.</div>'
    '<div class="tw"><table class="tbl"><thead><tr><th>Función</th><th>Qué sale</th><th>Cuándo</th></tr></thead><tbody>'
    + "".join(f'<tr><td><b>{a}</b></td><td>{b}</td><td>{c}</td></tr>' for a, b, c in _sale)
    + '</tbody></table></div>' + _nunca)

_priv_c = (
    '<div class="g g2"><div><span class="k">Privacidad</span><div class="d h2">Cuatro frases, sin letra pequeña.</div></div>'
    '<div class="col"><p class="lede">Tú eliges dónde viven tus datos: en tu iPhone y tu iCloud, sin cuenta de Yala, o en tu cuenta en la nube, con Apple o Google.</p>'
    '<p class="lede">No nos conectamos a tu banco ni entramos a tu correo. Solo leemos lo que tú nos pasas: un archivo, una captura o un aviso reenviado.</p>'
    '<p class="lede">Si conectas tu IA, puede leer tus datos y dejar borradores. No cambia ni borra nada.</p>'
    '<p class="lede">Algo sale del teléfono si eliges la nube o usas Compartido, si activas Yala IA, voz o foto, para los tipos de cambio y para una analítica mínima sin tus datos. <u>Privacidad</u>.</p></div></div>')

PRIVACIDAD = dict(
    id="privacidad", titulo="Privacidad y confianza",
    hoy=cap("privacidad", "Sección Privacidad de hoy"),
    hoy_nota="«Tres frases, sin letra pequeña.» Es honesta y se queda corta: dice «importas tú, desde un archivo» cuando ya hay "
             "correo del banco y Tu IA, y sigue diciendo «Grupos».",
    anadir=["El correo del banco y Tu IA, con lo que pueden y no pueden hacer.",
            "La elección entre iCloud privado y cuenta en la nube, a la vista."],
    quitar=["«Importas tú, cuando quieras, desde un archivo» como única vía.", "«Grupos» por «Compartido»."],
    enfocar="Yala no entra a tu banco ni a tu correo: solo lee lo que tú le pasas. Es lo que más separa a Yala de las apps que piden claves.",
    alts=[
        alt("A", "Tú eliges dónde viven", _priv_a,
            "Dos tarjetas con los dos modos y una fila con lo que Yala nunca hace. El detalle queda en la Política.",
            "Pequeño. No toca el texto legal.", "9 claves por idioma. Hay que revisarlas contra la Política en cada idioma.", rec=True),
        alt("B", "Qué sale del teléfono, y cuándo", _priv_b,
            "Una tabla de seis filas: función, qué sale y cuándo. Es la sección 2 a 9 de la Política en una pantalla.",
            "Mediano: cada celda tiene que decir lo mismo que la Política, en 11 idiomas, y actualizarse con ella.",
            "18 celdas por idioma, con revisión legal."),
        alt("C", "Las frases de hoy, al día", _priv_c,
            "Mismo diseño. Pasan de tres a cuatro frases y nombran el correo del banco, Tu IA y Compartido.",
            "Mínimo: cambio de textos.", "4 claves por idioma."),
    ],
    reco="A. La tabla de B es la más transparente, pero duplica la Política y obliga a mantener dos textos iguales: mejor enlazarla. C sirve como arreglo inmediato.",
    decide=["Si la tabla de B debería vivir dentro de la Política de Privacidad: es un cambio legal, queda pendiente de tu decisión.",
            "Si la portada dice «nosotros no podemos leerlos» del modo iCloud (hoy lo dice la Política)."],
)

# ───────────────────────── 8 · Dudas y ayuda
_dudas = ["¿Yala entra a mi banco o a mi correo?", "¿Compartir gastos cuesta?", "¿Puedo usar mi propia IA?",
          "¿Y mis pagos por Yape, Plin o tarjeta?", "¿Qué pasa si cambio de teléfono?", "¿Y si dejo de pagar Pro?"]
_temas = [("play", "Empezar", "Primeros pasos y 12 guías con clips"), ("users", "Compartido", "Personas, boletas y grupos"),
          ("mail", "Bandeja y correo del banco", "Configurar el reenvío y Apple Pay"), ("spark", "Tu IA", "Conectar Claude, ChatGPT o Grok"),
          ("card", "Pro y pagos", "Prueba, cobros y cancelar"), ("lock", "Tus datos", "Exportar, vaciar y eliminar tu cuenta")]
_faq_a = (
    '<span class="k">Ayuda</span><div class="d h2">¿En qué te ayudamos?</div>'
    '<div class="input">' + ic("search", 16) + ' Busca: «reenviar correo», «saldar», «cancelar Pro»…</div>'
    '<div class="g g3">' + "".join(
        f'<div class="card col" style="gap:6px"><span class="bi">{ic(i, 18)}</span><b>{t}</b><span class="s">{d}</span></div>'
        for i, t, d in _temas) + '</div>'
    '<div class="h3" style="margin-top:8px">Las seis dudas de la portada</div><div class="rows">'
    + "".join(f'<div class="rw"><span>{q}</span>{ic("plus", 14)}</div>' for q in _dudas) +
    '</div><p class="s">¿No está tu duda? Escríbenos a admin@yala-app.pe.</p>')

_guias = ["Crear tu primera cuenta", "Armar un presupuesto", "Registrar con Apple Pay", "Reenviar el correo del banco",
          "Dividir una boleta", "Conectar tu IA"]
_faq_b = (
    '<span class="k">Ayuda</span><div class="d h2">Míralo en 20 segundos.</div>'
    '<p class="lede">Las mismas guías que trae la app, con sus clips, también en la web.</p><div class="g g3">'
    + "".join(f'<div class="card col" style="gap:8px"><div class="clip">{ic("play", 22)}</div><b>{g}</b>'
              f'<span class="s">3 pasos · clip de la app</span></div>' for g in _guias)
    + '</div><p class="s">12 guías y 38 clips. Debajo, las dudas frecuentes y el contacto.</p>')

_faq_c = (
    '<div class="g g2"><div class="col"><span class="k">Arreglos</span><div class="d h2">Una sola página de ayuda, legible.</div>'
    + lista(["El tema claro deja de pintar texto oscuro sobre tarjetas oscuras.",
             "Salen «reportes avanzados» de los dos textos que lo prometen.",
             "/support y /preguntas-frecuentes pasan a ser una sola página.",
             "Las nueve dudas viejas se cambian por las de la portada, al día."]) + '</div>'
    '<div class="card col" style="gap:10px"><b>Centro de Ayuda</b>'
    '<div class="rows">' + "".join(f'<div class="rw"><span>{q}</span>{ic("plus", 14)}</div>' for q in _dudas[:4]) + '</div>'
    '<span class="btn ghost sm">Escríbenos: admin@yala-app.pe</span></div></div>')

FAQ = dict(
    id="ayuda", titulo="Dudas frecuentes y ayuda",
    hoy=cap("faq", "Dudas de la portada de hoy") + cap("pag-soporte", "Página de ayuda de hoy", alto=True),
    hoy_nota="La portada tiene seis dudas y ninguna habla de la Bandeja, Compartido o Tu IA. La página de ayuda tiene otras nueve, "
             "más viejas, promete «reportes avanzados» en dos sitios y en tema claro no se lee: los títulos salen oscuros sobre tarjetas oscuras. Míralo arriba con el tema claro.",
    anadir=["Tres dudas nuevas: banco y correo, cuánto cuesta compartir, usar tu propia IA.",
            "Temas de ayuda que coinciden con las secciones de la app.", "Los clips de los tutoriales de la app."],
    quitar=["«Reportes avanzados» de la ayuda.", "Las dos listas de dudas distintas: queda una.",
            "«Respuesta rápida» y «Soporte personalizado» como insignias: son promesas sin respaldo."],
    enfocar="Responder lo que frena una descarga hoy: ¿entra a mi banco?, ¿cuesta compartir?, ¿pierdo algo si dejo Pro?",
    alts=[
        alt("A", "Ayuda por temas", _faq_a,
            "Buscador, seis temas que llevan a sus guías y las seis dudas de la portada. Una sola lista de dudas para todo el sitio.",
            "Mediano: página nueva. El buscador puede ser un filtro simple sobre las dudas.",
            "Unas 30 claves por idioma, y retira 25 viejas.", rec=True),
        alt("B", "Ayuda con los clips de la app", _faq_b,
            "La ayuda es una galería de las 12 guías de la app con sus clips. Las dudas y el contacto van debajo.",
            "Grande: sacar los 38 clips de la app y pesarlos para web. Hay una sola versión de cada clip, no una por idioma.",
            "Texto de 12 guías por idioma. Los clips habría que grabarlos por idioma o dejar la única versión que hay."),
        alt("C", "Solo los arreglos", _faq_c,
            "No se rediseña nada. Se arregla el tema claro, se quitan las promesas y se unen las dos páginas.",
            "Pequeño. Lo del tema claro y las promesas es un arreglo que puede salir ya.",
            "2 claves cambiadas por idioma y 18 que se retiran."),
    ],
    reco="C primero, como arreglo, porque hoy hay una página que no se lee. Después A. B vale la pena cuando haya tiempo para los clips.",
    decide=["Si se quitan las insignias «Respuesta rápida» y «Soporte personalizado».",
            "Si los clips de la app se publican en la web."],
)

# ───────────────────────── 9 · Navegación y pie
def _pie(cols):
    return ('<div class="foot">' + "".join(
        '<div class="col" style="gap:6px"><b>' + t + '</b>' + "".join(f'<span class="s">{x}</span>' for x in xs) + '</div>'
        for t, xs in cols) + '</div>')


_PIE4 = [("Producto", ["Anotar gastos", "Bandeja y correo del banco", "Presupuestos", "Yala IA", "Planes"]),
         ("Compartir", ["Con una persona", "Dividir una boleta", "Grupos", "Traer de Splitwise"]),
         ("Ayuda", ["Dudas frecuentes", "Guías", "Contacto"]),
         ("Legal", ["Privacidad", "Términos", "Español · 11 idiomas"])]
_firma = '<p class="s" style="margin-top:14px">© 2026 Yala · Hecho en Lima</p>'
_nav_a = (nav(NAV_A, '<span class="btn ghost sm">Entrar</span>') +
          '<p class="s">«Entrar» lleva a Yala en el navegador y se enciende cuando salga la 2.4. El selector de tema pasa al pie.</p>'
          + _pie(_PIE4) + _firma)
_nav_b = (nav(["Planes"]) + '<p class="s">Arriba solo quedan el logo, Planes, el idioma y Descargar. Todo lo demás baja a un pie grande.</p>'
          + _pie(_PIE4) + _firma)
_nav_c = (nav(["Funciones ▾", "Planes", "Ayuda"]) +
          '<div class="card g g3" style="margin-top:-6px">' + "".join(
              f'<div class="col" style="gap:2px"><b>{t}</b><span class="s">{d}</span></div>' for t, d in [
                  ("Anotar gastos", "A mano, con Siri o widgets"), ("Bandeja", "Apple Pay, correo del banco, capturas"),
                  ("Compartido", "Personas, boletas y grupos"), ("Presupuestos", "Con alertas antes de pasarte"),
                  ("Tu IA y Yala IA", "Claude, ChatGPT, Grok o la de Yala"), ("Solo gastos", "Sin saldos ni ingresos")])
          + '</div><p class="s">El menú «Funciones» se abre con las páginas por función. El pie se queda como hoy, en una fila.</p>')

NAVEGACION = dict(
    id="navegacion", titulo="Navegación y pie",
    hoy=cap("cabecera", "Cabecera de hoy") + cap("pie", "Pie de hoy"),
    hoy_nota="El menú dice «Cómo funciona · Yala IA · Grupos · Privacidad · Planes». El pie es una fila de seis enlaces. "
             "Las páginas por función solo se alcanzan desde el pie, y solo en español e inglés.",
    anadir=["«Compartido», «Tu IA» y «Ayuda» en el menú.", "«Entrar», para Yala en el navegador, cuando salga la 2.4.",
            "Un pie con columnas que enlace todas las páginas por función."],
    quitar=["«Grupos» y «Yala IA» como entradas del menú.", "«Privacidad» del menú: baja al pie y a su bloque."],
    enfocar="Que el menú use las mismas palabras que la app y que cada función tenga un enlace a un toque.",
    alts=[
        alt("A", "Las palabras de la app", _nav_a,
            "Menú con cinco entradas y «Entrar». Pie en cuatro columnas con todas las funciones.",
            "Pequeño.", "8 rótulos por idioma. En los nueve idiomas sin páginas por función, el pie muestra menos enlaces.", rec=True),
        alt("B", "Menú mínimo, pie grande", _nav_b,
            "Arriba casi nada, para que el hero respire. La navegación completa vive en el pie.",
            "Pequeño. En escritorio se pierden los saltos rápidos a cada bloque.", "Los mismos rótulos que A."),
        alt("C", "Menú de funciones desplegable", _nav_c,
            "Un menú «Funciones» que abre un panel con seis páginas. Es el patrón de las webs de producto grandes.",
            "Mediano: el panel necesita teclado, foco y su versión de teléfono.",
            "12 claves por idioma, y solo tiene sentido donde existen las páginas (español e inglés)."),
    ],
    reco="A. C se justifica cuando las páginas por función existan en más idiomas.",
    decide=["Si «Entrar» aparece en el menú desde el día que salga Yala web."],
)

# ───────────────────────── 10 · Invitación
def _inv(cuerpo):
    return '<div class="inv">' + cuerpo + '</div>'


_avs = '<div class="row" style="justify-content:center;gap:6px">' + "".join(
    f'<span class="av" style="background:{c}">{n}</span>' for n, c in [("A", TEAL), ("B", VIOLETA), ("C", ROSA)]) + '</div>'
_inv_a = _inv(
    '<span class="bi big">' + ic("users", 26) + '</span><div class="d" style="font-size:28px">Viaje a Cusco</div>'
    '<p class="s">Ana te invita a llevar juntos los gastos del viaje</p>' + _avs +
    '<span class="s">Ana, Beto y Camila ya están</span>'
    '<div class="rows" style="text-align:left"><div class="rw"><span>Hospedaje · pagó Ana</span><b>S/ 540.00</b></div>'
    '<div class="rw teal"><span>Yala calcula quién le debe a quién</span><b></b></div></div>'
    '<span class="btn lg">Descargar Yala</span><span class="btn ghost lg">Ya la tengo: abrir</span>'
    '<span class="s">Compartir en Yala es gratis. Solo iPhone.</span>')
_inv_b = _inv(
    '<span class="bi big">' + ic("users", 26) + '</span><div class="d" style="font-size:28px">Viaje a Cusco</div>'
    '<p class="s">Ana te invita</p><span class="btn lg">Unirme en Yala</span>'
    '<span class="s">Si no tienes la app, este botón te lleva a descargarla y vuelve aquí solo.</span>'
    '<div class="card row" style="gap:12px;text-align:left"><span class="qr">' + ic("qr", 40) + '</span>'
    '<span class="s"><b>¿Estás en una computadora?</b><br>Escanea el código con tu iPhone.</span></div>')
_inv_c = _inv(
    '<span class="bi big">' + ic("user", 26) + '</span><div class="d" style="font-size:28px">Ana te invita a Yala</div>'
    '<p class="s">Para seguir juntos los gastos que comparten</p>'
    '<div class="rows" style="text-align:left"><div class="rw teal"><span>Le debes a Ana</span><b>S/ 30.00</b></div></div>'
    '<span class="btn lg">Descargar Yala</span><span class="btn ghost lg">Ya la tengo: abrir</span>'
    '<span class="s">Compartir en Yala es gratis. Solo iPhone.</span>')

INVITACION = dict(
    id="invitacion", titulo="La página de invitación",
    hoy=cap("pag-invitacion-grupo", "Invitación a un grupo, hoy") + cap("pag-invitacion-persona", "Invitación de una persona, hoy"),
    hoy_nota="Es la primera pantalla de Yala para quien llega por un amigo. Ya distingue grupo y persona y da dos pasos claros. "
             "No dice que compartir es gratis ni enseña qué va a encontrar, y en una computadora no ofrece cómo seguir en el teléfono.",
    anadir=["«Compartir en Yala es gratis.»", "Quiénes ya están en el grupo, a la vista.", "Un código QR cuando se abre en una computadora."],
    quitar=["Los pasos numerados 1 y 2, si un solo botón puede hacer las dos cosas."],
    enfocar="La persona invitada no eligió Yala: hay que decirle en cinco segundos qué es, que no cuesta y qué botón tocar.",
    alts=[
        alt("A", "Qué te espera", _inv_a,
            "Misma tarjeta, con los miembros, un ejemplo de lo que verá y la frase de que es gratis.",
            "Pequeño. Los datos ya vienen en el enlace: nombre, color, miembros y quién invita.",
            "5 claves por idioma. Esta página usa el idioma del navegador y ya está en los 11.", rec=True),
        alt("B", "Un solo botón", _inv_b,
            "Un botón que abre la app o lleva a descargarla, y un QR en escritorio.",
            "Mediano: detectar si la app está instalada no es fiable en iPhone; hay que probarlo en el teléfono de pruebas.",
            "4 claves por idioma."),
        alt("C", "Con tu saldo real", _inv_c,
            "La invitación ya dice cuánto debes o te deben, antes de instalar nada.",
            "Grande, y abre una pregunta de privacidad: enseñar importes en una página pública con solo tener el enlace.",
            "3 claves por idioma."),
    ],
    reco="A, y el QR de B para escritorio. C no la recomiendo: hoy la web promete que los importes solo los ven los miembros.",
    decide=["Si la invitación puede mostrar importes reales (C). Mi recomendación es que no."],
)

# ───────────────────────── 11 · Páginas por función
_PAGS_HOY = ["Anotar gastos", "Leer comprobantes", "Voz y foto", "Yala IA", "Presupuestos", "Dividir gastos"]
_PAGS_NUEVAS = ["Correo del banco", "Bandeja", "Tu IA", "Dividir una boleta", "Solo gastos"]
_pf_a = (
    '<div class="g g-hero"><div class="col"><span class="s">Inicio / Funciones / Correo del banco</span>'
    '<span class="k">Plan Gratis</span><div class="d h2">Reenvía el aviso de tu banco y Yala lo anota</div>'
    '<p class="lede">Yala te da una dirección solo tuya. Reenvías ahí los avisos de tu banco y llegan a tu Bandeja como borradores.</p>'
    '<div class="g g3">' + _paso(1, "Activa", "En Ajustes, Correo del banco.") + _paso(2, "Reenvía", "Una regla en tu correo.")
    + _paso(3, "Confirma", "En tu Bandeja.") + '</div><div class="row">' + btn() + '</div></div>'
    + tel("Bandeja de Entrada", "".join(BANDEJA[:2]), 256, '<div class="clipbar">' + ic("play", 14) + ' Ver el clip · 20 s</div>') + '</div>'
    '<div class="row" style="margin-top:16px">' + "".join(f'<span class="chip">{p}</span>' for p in _PAGS_HOY)
    + "".join(f'<span class="chip on">{p}</span>' for p in _PAGS_NUEVAS) + '</div>'
    '<p class="s">Once páginas: las seis de hoy y cinco nuevas (resaltadas). Todas con captura, pasos y su clip.</p>')

_pf_b = (
    '<span class="k">Guías</span><div class="d h2">Cuatro guías en vez de once páginas.</div><div class="g g2">'
    + "".join(f'<div class="card col" style="gap:6px"><span class="bi">{ic(i, 20)}</span><div class="h3">{t}</div><p class="s">{d}</p></div>'
              for i, t, d in [("pencil", "Anotar", "A mano, con Siri, por voz y con foto."),
                              ("mail", "Que se anote solo", "Bandeja, Apple Pay, correo del banco y Tu IA."),
                              ("users", "Compartir", "Con una persona, una boleta o un grupo."),
                              ("chart", "Entender", "Presupuestos, salud financiera, Yala IA y Solo gastos.")])
    + '</div><p class="s">Cada guía es una página larga con sus funciones una debajo de otra.</p>')

_pf_c = (
    '<span class="k">Funciones</span><div class="d h2">Las seis de hoy, y dos más.</div><div class="row">'
    + "".join(f'<span class="chip">{p}</span>' for p in _PAGS_HOY[:5])
    + '<span class="chip on">Compartido (antes «Dividir gastos»)</span><span class="chip on">Correo del banco</span><span class="chip on">Tu IA</span></div>'
    '<p class="s">La plantilla de texto se queda como está. Se reescribe una página y se suman dos.</p>')

PAGINAS = dict(
    id="paginas", titulo="Las páginas por función",
    hoy=cap("pag-funciones", "Índice de funciones de hoy", alto=True) + cap("pag-funcion-yala-ia", "Página de Yala IA de hoy", alto=True),
    hoy_nota="Seis páginas, en español e inglés, pensadas para que Google y las IA encuentren cada función. Son solo texto, "
             "sin una imagen de la app. Faltan la Bandeja, el correo del banco, Tu IA, la boleta y Solo gastos, y «Dividir gastos» habla solo de grupos.",
    anadir=["Cinco páginas: Correo del banco, Bandeja, Tu IA, Dividir una boleta y Solo gastos.",
            "Una captura y un clip por página."],
    quitar=["Nada: las seis de hoy ya traen visitas de búsqueda y conviene no mover sus direcciones."],
    enfocar="Una página por cada cosa que alguien busca: «app que lee correo del banco», «dividir boleta», «conectar ChatGPT a mis gastos».",
    alts=[
        alt("A", "Once páginas con imagen", _pf_a,
            "Plantilla nueva con captura, tres pasos y clip. Cinco páginas más.",
            "Mediano a grande: cinco textos largos en dos idiomas, once capturas y la plantilla.",
            "Solo español e inglés, como se decidió el 4 de noviembre. Abrirlas a más idiomas es otra decisión.", rec=True),
        alt("B", "Cuatro guías largas", _pf_b,
            "Se agrupan las funciones en cuatro guías. Menos páginas que mantener.",
            "Mediano. Cambia direcciones que ya están en Google: pide redirecciones y se pierde una página por búsqueda.",
            "Español e inglés."),
        alt("C", "Seis más dos", _pf_c,
            "No se toca la plantilla. Se actualiza «Dividir gastos» y se añaden Correo del banco y Tu IA.",
            "Pequeño.", "Español e inglés: tres textos."),
    ],
    reco="A, empezando por los textos de C. Las páginas nuevas son las que nadie más puede escribir.",
    decide=["Si las páginas por función se abren a más idiomas además de español e inglés."],
)

# ───────────────────────── 12 · Yala en el navegador y el cierre
_cierre_a = (
    '<div class="panel surf"><div class="g g2"><div class="col"><span class="k">También en tu navegador ' + tag("soon") + '</span>'
    '<div class="d h2">Tu Panel, en la pantalla grande.</div>'
    '<p class="lede">Mira tu mes y anota desde la computadora. Lo que anotas ahí llega a tu Bandeja.</p>'
    '<div class="row"><span class="btn ghost">Entrar a Yala web</span><span class="s">Con tu cuenta en la nube.</span></div></div>'
    '<div class="browser"><div class="bbar"><i></i><i></i><i></i><span>app.yala-app.pe</span></div><div class="col" style="gap:8px;padding:14px">'
    '<div class="row" style="justify-content:space-between"><b>Panel</b><span class="aa" style="font-size:22px">S/ 6,437.00</span></div>'
    + ar("cart", AMBAR, "Wong", "Supermercado", "S/ 86.40") + ar("car", VIOLETA, "Taxi al aeropuerto", "Transporte", "S/ 18.50")
    + '</div></div></div></div>'
    '<div class="ctr" style="margin-top:40px"><div class="d h1">Ya la <span class="pink">hiciste.</span></div>'
    '<p class="s" style="max-width:520px">«Yala» viene de «ya la hice». La hice para mí, en Lima, y resultó que más gente la quería. — Jürgen</p>'
    + btn() + '</div>')

_cierre_b = (
    '<div class="panel surf" style="max-width:640px"><span class="k">Por qué existe Yala</span>'
    '<p class="lede" style="font-size:21px">«Yala» viene de «ya la hice». Las apps de finanzas existían, pero yo no las usaba: '
    'registrar era un trabajo. Quería una que cupiera en el tiempo que tarda en llegar el vuelto.</p>'
    '<div class="row"><span class="av" style="background:' + TEAL + '">J</span><span><b>Jürgen</b><br><span class="s">Lima, Perú · hace Yala</span></span></div></div>'
    '<div class="ctr" style="margin-top:40px"><div class="d h1">Ya la <span class="pink">hiciste.</span></div>' + btn() +
    '<span class="s">Yala web no se anuncia en la portada: solo el botón «Entrar» del menú.</span></div>')

CIERRE = dict(
    id="cierre", titulo="Yala en el navegador y el cierre de la página",
    hoy=cap("porque", "Bloque «Por qué existe Yala» de hoy") + cap("cierre", "Cierre de hoy"),
    hoy_nota="«Por qué existe Yala» ocupa un bloque entero entre Privacidad y Planes. El cierre repite el titular y el botón. "
             "Yala en el navegador no se menciona: llega con la 2.4.",
    anadir=["Una franja para Yala en el navegador, lista para encenderse el día que salga."],
    quitar=["El bloque «Por qué existe Yala» como sección: su mejor frase pasa al cierre, firmada."],
    enfocar="Terminar con la marca y con una persona detrás, en dos líneas.",
    alts=[
        alt("A", "Franja de Yala web y cierre firmado", _cierre_a,
            "Antes del cierre, una franja presenta Yala en el navegador. El cierre lleva la nota de Jürgen en una línea.",
            "Pequeño. La franja se construye apagada y se enciende con la 2.4.",
            "6 claves por idioma. La dirección app.yala-app.pe no se traduce.", rec=True),
        alt("B", "Como hoy", _cierre_b,
            "El bloque de Jürgen se queda entero. Yala web solo aparece como «Entrar» en el menú.",
            "Ninguno.", "Sin cambios."),
    ],
    reco="A. La historia del nombre funciona mejor como firma que como sección, y Yala web necesita un lugar en la portada cuando exista.",
    decide=["Si la nota personal se reduce a una línea en el cierre.",
            "Si Yala web se anuncia en la portada el mismo día que sale."],
)

SECCIONES_B = [PRIVACIDAD, FAQ, NAVEGACION, INVITACION, PAGINAS, CIERRE]
