"""Secciones 0 a 6: el hilo de la portada, hero, funciones, IA, Compartido, Bandeja y precios."""
from piezas import *  # noqa: F401,F403

NAV_HOY = ["Cómo funciona", "Yala IA", "Grupos", "Privacidad", "Planes"]
NAV_A = ["Funciones", "Compartido", "Tu IA", "Planes", "Ayuda"]
NOTA_CTA = '<span class="s">Gratis. Sin cuenta si usas tu iCloud. No se conecta a tu banco.</span>'


def esq(items):
    """Esquema de la portada: un bloque por fila, con lo que es nuevo, lo que se mueve y lo que sale."""
    marca = {"": "", "new": '<span class="tag new">NUEVO</span>', "mov": '<span class="tag soon">CAMBIA</span>',
             "out": '<span class="tag out">SALE</span>'}
    filas = "".join(
        f'<li class="{t}"><span class="en">{i + 1}</span><span class="eb"><b>{n}</b><span class="s">{d}</span></span>{marca[t]}</li>'
        for i, (n, d, t) in enumerate(items))
    return f'<ol class="esq">{filas}</ol>'


def alt(letra, nombre, html, que, tam, idiomas, rec=False):
    return dict(l=letra, nombre=nombre, html=html, que=que, tam=tam, idiomas=idiomas, rec=rec)


# ───────────────────────── 0 · El hilo de la portada
HILO = dict(
    id="hilo", titulo="El hilo de la portada",
    hoy=cap("portada-completa", "La portada completa de hoy", alto=True),
    hoy_nota="Diez bloques: hero, Anota, Entiende, Yala IA, Grupos, Privacidad, Por qué existe Yala, Planes, dudas y cierre. "
             "La mitad de la página habla de anotar a mano y de una función Pro.",
    anadir=["Un bloque para lo que llega solo a la Bandeja: Apple Pay, correo del banco, capturas y tu IA.",
            "Compartido sube: es gratis y es por donde llega gente nueva."],
    quitar=["«Por qué existe Yala» como bloque propio: pasa a una línea firmada en el cierre.",
            "Las tres cifras de la captura de ejemplo en «Entiende»."],
    enfocar="Que la página cuente en orden lo que hoy distingue a Yala: se anota casi solo, compartir es gratis y a fin de mes hay un número.",
    alts=[
        alt("A", "Llega solo, comparte, entiende", esq([
            ("Hero", "«Ya la hiciste.» con la Bandeja como demostración", "mov"),
            ("Llega solo", "Apple Pay, correo del banco, captura y tu IA en una Bandeja", "new"),
            ("Compartido", "Una persona, una boleta o un grupo. Gratis.", "mov"),
            ("Entiende", "A fin de mes, un número. Y «Solo gastos».", "mov"),
            ("Tu IA y Yala IA", "La IA que ya usas, gratis. La de Yala, en Pro.", "mov"),
            ("Tus datos", "Tú eliges dónde viven", ""),
            ("Planes", "Las ocho puertas reales de Pro", "mov"),
            ("Dudas y cierre", "Con la nota de Jürgen en una línea", ""),
        ]), "Ocho bloques en vez de diez. Lo nuevo entra arriba y cada bloque tiene una sola idea.",
            "Mediano. Es el orden que usan las demás propuestas recomendadas.",
            "Los mismos 11 idiomas de hoy; el texto nuevo es de los bloques 2, 3 y 5.", rec=True),
        alt("B", "Tres verbos", esq([
            ("Hero", "«Ya la hiciste.» y los tres verbos como índice", "mov"),
            ("Anota", "A mano, o que llegue solo a la Bandeja", "mov"),
            ("Comparte", "Compartido entero", "mov"),
            ("Entiende", "El número, Yala IA y tu IA", "mov"),
            ("Planes", "Gratis y Pro", "mov"),
            ("Dudas y cierre", "Privacidad pasa a ser la primera duda", "mov"),
        ]), "Página corta, de seis bloques. Lo nuevo se reparte dentro de cada verbo y Privacidad pierde su bloque.",
            "Mediano. Menos texto que traducir, pero la Bandeja y Tu IA quedan menos visibles.",
            "Menos claves que hoy: se borran más de las que se crean."),
        alt("C", "Elige tu camino", esq([
            ("Hero con tres caminos", "«Solo quiero anotar», «Comparto gastos», «Quiero que se anote solo»", "new"),
            ("El bloque del camino elegido", "Sube al segundo lugar según lo que tocó la persona", "new"),
            ("Los otros dos bloques", "Debajo, en el orden de A", "mov"),
            ("Tus datos", "Tú eliges dónde viven", ""),
            ("Planes", "Las ocho puertas reales de Pro", "mov"),
            ("Dudas y cierre", "", ""),
        ]), "La portada se reordena según lo que la persona dice que busca.",
            "Grande. Necesita JavaScript que reordene y cuidar que Google siga viendo una sola página.",
            "Igual que A, más los tres rótulos del selector."),
    ],
    reco="A. Pone primero lo que la web no cuenta y deja cada idea en su bloque. C es atractiva pero es la más cara de construir y de probar.",
    decide=["El orden de los bloques de la portada."],
)

# ───────────────────────── 1 · Hero
_hero_a = nav(NAV_A) + (
    '<div class="g g-hero"><div class="col">'
    '<span class="k">Finanzas personales · iPhone</span>'
    '<div class="d h1">Ya la <span class="pink">hiciste.</span></div>'
    '<p class="lede">Pagas, y el gasto ya está en Yala. Con Apple Pay, con el aviso de tu banco o con una captura, '
    'llega a tu Bandeja. Tú solo confirmas.</p>'
    '<div class="row"><span class="chip on">' + ic("card", 14) + 'Apple Pay</span><span class="chip">' + ic("mail", 14) +
    'Correo del banco</span><span class="chip">' + ic("image", 14) + 'Captura</span><span class="chip">' + ic("pencil", 14) +
    'Escríbelo</span></div>'
    '<div class="card">' + ar("cart", AMBAR, "Wong", "Supermercado · Tarjeta ··4821 · Hoy, 9:41", "S/ 86.40",
                             '<span class="srcs">' + fuente("card", "Apple Pay") + '</span>') + '</div>'
    '<p class="s">Así llega una compra pagada con Apple Pay. Toca otro origen para ver cómo llega.</p>'
    '<div class="row">' + btn() + NOTA_CTA + '</div>'
    '</div>' + tel("Bandeja de Entrada", "".join(BANDEJA),
                   pie='<div class="scr-cta">Confirmar los 3</div>') + '</div>')

_hero_b = nav(NAV_A) + (
    '<div class="g g-hero"><div class="col">'
    '<span class="k">Finanzas personales · iPhone</span>'
    '<div class="d h1">Ya la <span class="pink">hiciste.</span></div>'
    '<p class="lede">Yala es la app para anotar gastos en lo que tarda el vuelto. Anótalo en dos toques y a fin de mes '
    'te dice cómo vas, en un número.</p>'
    '<div class="row"><span class="chip on">Anota un gasto</span><span class="chip">Divide una cuenta</span></div>'
    '<div class="input">almuerzo 24 <b>@efectivo</b> <b>!restaurantes</b> <b>#trabajo</b></div>'
    '<div class="card">' + ar("cup", ROSA, "Almuerzo", "Restaurantes · Efectivo · #trabajo · Hoy", "S/ 24.00") + '</div>'
    '<p class="s">Así se anota en el plan gratis: con @cuenta, !categoría y #etiqueta, sin salir del teclado.</p>'
    '<div class="row">' + btn() + NOTA_CTA + '</div>'
    '</div>' + tel_img("panel-hero", "Panel de Yala") + '</div>')

_hero_c = nav(NAV_A) + (
    '<div class="g g-hero"><div class="col">'
    '<span class="k">Finanzas personales y compartidas · iPhone</span>'
    '<div class="d h1">Ya la <span class="pink">hiciste.</span></div>'
    '<p class="lede">Anota lo tuyo en dos toques y divide lo compartido con quien sea, sin crear un grupo. '
    'Compartir en Yala es gratis.</p>'
    '<div class="card col" style="gap:12px"><div class="row" style="justify-content:space-between"><b>Cena del viernes</b>'
    '<span class="aa" style="font-size:20px">S/ 180.00</span></div>'
    '<div class="row"><span class="chip on">Ana</span><span class="chip on">Beto</span><span class="chip on">Camila</span>'
    '<span class="chip">' + ic("plus", 13) + 'Alguien más</span></div>'
    '<div class="rows"><div class="rw"><span>Cada uno pone</span><b>S/ 60.00</b></div>'
    '<div class="rw teal"><span>Beto y Camila le deben a Ana, que pagó</span><b>S/ 120.00</b></div></div></div>'
    '<p class="s">Prueba a sumar o quitar a alguien. En la app también se reparte por línea de la boleta.</p>'
    '<div class="row">' + btn() + NOTA_CTA + '</div>'
    '</div>' + tel_img("grupos", "Saldos de un grupo") + '</div>')

HERO = dict(
    id="hero", titulo="Hero y primera pantalla",
    hoy=cap("hero", "Hero de hoy"),
    hoy_nota="«Ya la hiciste.» con una demo que entiende una frase. La demo enseña Yala IA, que es de pago: "
             "lo primero que prueba un visitante no viene en el plan gratis.",
    anadir=["Lo que llega solo: Apple Pay, correo del banco y capturas como origen de un gasto.",
            "Una demo que enseñe algo que el plan gratis sí hace."],
    quitar=["La nota «Así lo entiende Yala IA, la función Pro» debajo de la demo."],
    enfocar="«Ya la hiciste.» se queda: es la marca. Cambia lo que demuestra la primera pantalla.",
    alts=[
        alt("A", "Se anota solo", _hero_a,
            "La demo pasa de «escribe una frase» a «elige de dónde llega el gasto». El teléfono muestra la Bandeja con tres borradores.",
            "Mediano: demo nueva (cuatro estados) y una captura real de la Bandeja en cada idioma de las capturas (es y en).",
            "Subtítulo, cuatro rótulos y una nota: 6 claves por idioma. El correo del banco pide la cuenta en la nube: va en la nota al pie.",
            rec=True),
        alt("B", "La demo, pero del plan gratis", _hero_b,
            "Mismo hero y mismo teléfono. La demo enseña los atajos @cuenta, !categoría y #etiqueta y suma una segunda pestaña para dividir una cuenta.",
            "Pequeño: se reescribe el intérprete de la demo, que hoy imita a la IA.",
            "3 claves nuevas por idioma. Los ejemplos de la demo ya están traducidos."),
        alt("C", "Con quien sea", _hero_c,
            "La primera pantalla vende Compartido: una cuenta de S/ 180 entre tres, que se recalcula al tocar los nombres.",
            "Mediano: calculadora nueva. Cambia la promesa principal de la web de «tus finanzas» a «lo tuyo y lo compartido».",
            "Subtítulo y 6 rótulos por idioma. Los nombres de ejemplo se adaptan por idioma, como hoy en Grupos."),
    ],
    reco="A. Es lo que ninguna otra app de gastos de la región enseña en su primera pantalla. Si prefieres que la puerta de entrada sea Compartido, C; y B es el arreglo mínimo si no se toca nada más.",
    decide=["Qué demuestra la primera pantalla: la Bandeja (A), anotar gratis (B) o Compartido (C).",
            "Si el subtítulo puede decir «Pagas, y el gasto ya está en Yala», sabiendo que Apple Pay se activa con un atajo."],
)

# ───────────────────────── 2 · Funciones
def _pieza(icono, titulo, texto, etiqueta="", grande=False):
    c = "card bp big" if grande else "card bp"
    return (f'<div class="{c}"><span class="bi">{ic(icono, 20)}</span><div class="h3">{titulo} {etiqueta}</div>'
            f'<p class="s">{texto}</p></div>')


_fun_a = (
    '<span class="k">Funciones</span><div class="d h2">Lo que haces con Yala, de un vistazo.</div>'
    '<div class="bento">'
    + _pieza("pencil", "Anota en dos toques", "Escribe qué fue y cuánto. Con @cuenta, !categoría y #etiqueta queda listo sin salir del teclado.", tag("free"), True)
    + _pieza("chart", "A fin de mes, un número", "Tu salud financiera sobre 100: presupuestos, ritmo y compromisos. Y cuánto llevas frente al mes pasado.", tag("free"), True)
    + _pieza("minus", "Solo gastos", "¿No quieres saldos ni ingresos? Actívalo y Yala muestra solo lo que gastas.", tag("new"))
    + _pieza("grid", "Widgets y Siri", "Tu saldo y tus presupuestos en la pantalla de inicio. Anota con un atajo.")
    + _pieza("import", "Importa sin duplicar", "Trae el Excel o CSV de tu banco. Si lo importas dos veces, Yala salta lo que ya estaba.", tag("new"))
    + _pieza("mic", "Voz y foto", "Dicta el gasto o fotografía el recibo. Tú confirmas.", tag("pro"))
    + '</div><p class="s">Cada pieza abre su página con los pasos. ' + ic("play", 12) + ' 38 clips cortos de la app la enseñan por dentro.</p>')

_fun_b = (
    '<span class="k">Funciones</span><div class="d h2">Casi todo es gratis. Esto es lo que suma Pro.</div>'
    '<div class="g g2">'
    '<div class="panel surf col"><div class="row"><div class="h3">Con Yala Gratis</div>' + tag("free") + '</div>' + lista([
        "Anotar a mano, con atajos de Siri y desde widgets", "4 cuentas y 3 presupuestos con alertas",
        "Compartido completo: personas, boletas y grupos", "Correo del banco y avisos de Apple Pay en tu Bandeja",
        "Tu IA: conecta Claude, ChatGPT o Grok", "Importar y exportar en CSV o Excel", "Más de 50 divisas"]) + '</div>'
    '<div class="panel indigo col"><div class="row"><div class="h3">Yala Pro suma</div>' + tag("pro") + '</div>' + lista([
        "Dictar tus gastos", "Leer recibos, capturas y PDF", "Yala IA: pregúntale cómo vas",
        "Resúmenes de tu mes con IA", "Cuentas y presupuestos sin límite", "Temas e íconos Pro"]) +
    '<p class="s">1 mes de prueba gratis. Si dejas Pro, tus datos se quedan.</p></div></div>')

_tl = [("8:10", "cup", ROSA, "Café", "Apple Pay lo deja en tu Bandeja", "S/ 9.50"),
       ("13:30", "users", TEAL, "Almuerzo con Ana y Beto", "Divides la boleta, sin crear grupo", "S/ 28.00"),
       ("19:05", "cart", AMBAR, "Wong", "Llega el aviso de tu banco y se une al de Apple Pay", "S/ 86.40"),
       ("Fin de mes", "chart", INDIGO, "Salud financiera: 95 sobre 100", "Un número, y qué presupuesto se está pasando", "")]
_fun_c = (
    '<span class="k">Un día con Yala</span><div class="d h2">No cambias tu día. Yala lo sigue.</div><div class="tl">'
    + "".join(f'<div class="tli"><span class="tlh">{h}</span>{ar(i, c, t, m, a)}</div>' for h, i, c, t, m, a in _tl)
    + '</div>')

FUNCIONES = dict(
    id="funciones", titulo="Funciones: cuáles destacar y cuáles bajar",
    hoy=cap("anota", "Sección Anota de hoy") + cap("entiende", "Sección Entiende de hoy"),
    hoy_nota="Dos bloques. «Anota» da tres formas de anotar y dos son de pago. «Entiende» apoya su mensaje en tres cifras "
             "sacadas de una captura de ejemplo, con una aclaración debajo.",
    anadir=["«Solo gastos», para quien no quiere llevar saldos ni ingresos.",
            "Importar sin duplicar y deshacer una importación.",
            "Widgets, Siri y los 38 clips de los tutoriales de la app."],
    quitar=["Las cifras 95, S/ 66.55 y 27 con su aclaración «no son promedios de usuarios».",
            "Dos de tres formas de anotar marcadas PRO en el bloque principal."],
    enfocar="Anotar rápido gratis y entender el mes en un número. Lo de pago se rotula, no encabeza.",
    alts=[
        alt("A", "Tablero de funciones", _fun_a,
            "Un solo bloque en rejilla: dos piezas grandes (anotar y el número) y cuatro chicas. Cada pieza enlaza a su página.",
            "Mediano: un componente nuevo y seis textos cortos.",
            "12 claves por idioma. Las páginas por función solo existen en español e inglés: en los otros nueve la pieza no enlaza.", rec=True),
        alt("B", "Gratis y Pro, lado a lado", _fun_b,
            "La sección de funciones se vuelve la comparación honesta de planes. Sirve también de bloque de precios.",
            "Pequeño. Pero si se elige, la sección de precios queda en una línea con el precio.",
            "13 líneas por idioma, casi todas ya escritas en otra forma."),
        alt("C", "Un día con Yala", _fun_c,
            "Las funciones se cuentan como una línea de tiempo de un día y un fin de mes, con filas iguales a las de la app.",
            "Mediano: componente nuevo y textos con más voz, que piden revisión por idioma.",
            "8 claves por idioma. Marcas y horas de ejemplo se adaptan por país, como en la demo."),
    ],
    reco="A. Deja ver seis funciones sin leer párrafos y da entrada a las páginas por función. C es la que mejor se recuerda, pero repite el mensaje del bloque de la Bandeja.",
    decide=["Qué seis funciones van en el tablero.", "Si las tres cifras de ejemplo se van."],
)

# ───────────────────────── 3 · Yala IA y Tu IA
_chat_tu = ('<div class="col"><span class="bub-u">Anota 35 soles de taxi al aeropuerto</span>'
            '<span class="bub-a">Listo. Dejé el borrador en tu Bandeja de Yala: S/ 35.00 · Transporte. Confírmalo en la app.</span>'
            '<span class="bub-u">¿Cuánto llevo en restaurantes este mes?</span>'
            '<span class="bub-a">S/ 412 en 9 movimientos. El mes pasado, a esta fecha, llevabas S/ 365.</span></div>')
_chat_yala = ('<div class="col"><span class="bub-u">¿Cómo van mis gastos este mes?</span>'
              '<span class="bub-a">Llevas S/ 2,063, una media de S/ 66.55 al día. Se va sobre todo en Alimentación (56 %).</span></div>')
_ia_a = (
    '<span class="k">Inteligencia artificial</span><div class="d h2">Usa la IA que ya tienes. O la de Yala.</div>'
    '<div class="g g2">'
    '<div class="panel teal col"><div class="row"><div class="h3">Tu IA</div>' + tag("free") + '</div>'
    '<p class="lede">Conecta Claude, ChatGPT o Grok a Yala. Pregúntale por tus números o pídele que anote un gasto.</p>'
    + _chat_tu + '<p class="s">Lee tus datos y deja borradores en tu Bandeja. No cambia ni borra nada. '
    'Necesita tu cuenta en la nube. La desconectas cuando quieras.</p></div>'
    '<div class="panel indigo col"><div class="row"><div class="h3">Yala IA</div>' + tag("pro") + '</div>'
    '<p class="lede">El asistente dentro de la app. Conoce tus números y responde en lenguaje normal.</p>'
    + _chat_yala + '<p class="s">Solo funciona si tú la activas, y antes te decimos qué comparte.</p></div></div>')

_ia_b = (
    '<div class="panel teal"><div class="g g2"><div class="col"><span class="k">Tu IA ' + tag("free") + '</span>'
    '<div class="d h2">Tu asistente ya sabe anotar en Yala.</div>'
    '<p class="lede">Conecta Claude, ChatGPT o Grok una vez. Desde ahí le preguntas por tus finanzas o le dictas un gasto '
    'sin abrir la app.</p>'
    '<div class="row"><span class="chip on">Claude</span><span class="chip on">ChatGPT</span><span class="chip on">Grok</span></div>'
    '<p class="s">Lee y deja borradores. No cambia ni borra nada. Necesita tu cuenta en la nube. '
    'En ChatGPT pide un plan de pago de ChatGPT.</p></div>' + _chat_tu + '</div></div>'
    '<p class="s" style="margin-top:14px">¿Prefieres un asistente dentro de la app? Yala IA viene en Pro. ' + ic("arrow", 12) + ' Ver planes</p>')

_ia_c = (
    '<div class="panel indigo"><div class="g g2"><div class="col"><span class="k">Pregunta ' + tag("pro") + '</span>'
    '<div class="d h2">Pregúntale a Yala IA cómo vas.</div>'
    '<p class="lede">Un asistente que conoce tus números y responde en lenguaje normal. Si se lo pides, anota el gasto por ti.</p>'
    '<p class="s">Solo funciona si tú la activas, y antes te decimos qué comparte.</p></div>' + _chat_yala + '</div></div>'
    '<div class="card row" style="margin-top:14px;justify-content:space-between"><span><b>¿Ya usas Claude, ChatGPT o Grok?</b> '
    'Conéctalo a Yala y anota desde ahí. ' + tag("free") + '</span><span class="btn ghost sm">Cómo conectarlo</span></div>')

IA = dict(
    id="ia", titulo="Yala IA y Conecta tu IA",
    hoy=cap("yala-ia", "Sección Yala IA de hoy"),
    hoy_nota="Un panel para Yala IA, que es Pro. «Tu IA» no aparece en la portada: conectar Claude, ChatGPT o Grok es gratis "
             "y ya está en la app.",
    anadir=["«Tu IA»: Claude, ChatGPT o Grok conectados a Yala, gratis.",
            "Qué puede hacer y qué no: lee, deja borradores, no cambia ni borra."],
    quitar=["Nada de fondo. La nota legal del panel se acorta."],
    enfocar="Dos caminos claros: la IA que la persona ya paga, gratis en Yala, y el asistente propio en Pro.",
    alts=[
        alt("A", "Dos puertas", _ia_a,
            "El panel se parte en dos mitades iguales: Tu IA (gratis) y Yala IA (Pro), cada una con su conversación de ejemplo.",
            "Mediano: componente nuevo y un segundo chat de ejemplo.",
            "14 claves por idioma. Los nombres Claude, ChatGPT y Grok no se traducen.", rec=True),
        alt("B", "Tu IA primero", _ia_b,
            "Toda la sección es Tu IA, como la novedad. Yala IA baja a una línea que lleva a Planes.",
            "Pequeño. Yala IA pierde su escaparate en la portada y se queda en su página y en Planes.",
            "9 claves nuevas por idioma; se retiran 8 del panel de hoy."),
        alt("C", "El panel de hoy más una franja", _ia_c,
            "No se toca el panel de Yala IA. Debajo va una franja que presenta Tu IA y enlaza a su página.",
            "Pequeño: una franja y una página por función.",
            "3 claves por idioma."),
    ],
    reco="A. Tu IA es gratis y nadie más la tiene: merece el mismo peso que la función de pago. C si quieres salir esta semana.",
    decide=["Si Tu IA va al mismo nivel que Yala IA.",
            "Si se nombra a Claude, ChatGPT y Grok en la portada (hoy ya se nombran en la política de privacidad)."],
)

# ───────────────────────── 4 · Compartido
def _modo(icono, titulo, texto):
    return f'<div class="card col" style="gap:8px"><span class="bi">{ic(icono, 20)}</span><div class="h3">{titulo}</div><p class="s">{texto}</p></div>'


_comp_a = (
    '<div class="g g-hero-l">' + tel_img("grupos", "Saldos de un grupo", 220) + '<div class="col">'
    '<span class="k">Compartido ' + tag("free") + '</span><div class="d h2">¿Quién debe a quién? Yala lo sabe.</div>'
    '<p class="lede">El viaje, el depa, la cena. Anota como siempre: Yala reparte, simplifica las deudas y te dice a quién pagarle.</p>'
    '<div class="g g3">'
    + _modo("user", "Con una persona", "Invítala con un enlace. No hace falta crear un grupo.")
    + _modo("receipt", "Una boleta, ahora", "Fotografíala y reparte por igual o por línea.")
    + _modo("users", "Un grupo", "Para el viaje o la casa. Trae el tuyo de Splitwise o Tricount.")
    + '</div>' + SALDOS +
    '<p class="s">Todo Compartido es gratis. Saldas una parte o todo de una vez. Los importes solo los ven sus miembros.</p>'
    '</div></div>')

_boleta = [("2 lomos saltados", "S/ 76.00", ["Ana", "Beto"]), ("1 ceviche", "S/ 42.00", ["Camila"]),
           ("3 chichas", "S/ 24.00", ["Ana", "Beto", "Camila"]), ("Propina", "S/ 14.00", ["Ana", "Beto", "Camila"])]
_comp_b = (
    '<span class="k">Compartido ' + tag("free") + '</span><div class="d h2">Divide esta boleta. Sin crear un grupo.</div>'
    '<div class="g g2"><div class="card col" style="gap:10px"><div class="row" style="justify-content:space-between">'
    '<b>La Mar · viernes</b><span class="aa">S/ 156.00</span></div>'
    + "".join('<div class="bl"><span>' + n + '</span><span class="row" style="gap:4px">'
              + "".join(f'<span class="chip on xs">{p}</span>' for p in ps) + '</span><b>' + m + '</b></div>'
              for n, m, ps in _boleta)
    + '<p class="s">Toca un nombre para quitarlo de una línea.</p></div>'
    '<div class="col"><div class="rows"><div class="rw"><span>Ana, que pagó</span><b>S/ 50.67</b></div>'
    '<div class="rw teal"><span>Beto le debe a Ana</span><b>S/ 50.67</b></div>'
    '<div class="rw teal"><span>Camila le debe a Ana</span><b>S/ 54.67</b></div></div>'
    '<p class="lede">En la app es una foto: Yala lee las líneas y tú dices quién consumió qué.</p>'
    '<p class="s">También con una persona o con un grupo. Todo Compartido es gratis.</p>'
    '<div class="row">' + btn() + '</div></div></div>')

_comp_c = (
    '<div class="g g-hero-l">' + tel_img("grupos", "Saldos de un grupo", 220) + '<div class="col">'
    '<span class="k">Compartido ' + tag("free") + '</span><div class="d h2">¿Quién debe a quién? Yala lo sabe.</div>'
    '<p class="lede">El viaje, el depa, la cena. Anota como siempre: Yala reparte, simplifica las deudas y te dice a quién pagarle.</p>'
    + SALDOS +
    '<div class="card row" style="justify-content:space-between"><span><b>¿Vienes de Splitwise o Tricount?</b> '
    'Trae tu grupo con sus gastos y sigue donde lo dejaste.</span><span class="btn ghost sm">Cómo traerlo</span></div>'
    '<p class="s">Todo Compartido es gratis: grupos, personas y boletas.</p></div></div>')

COMPARTIDO = dict(
    id="compartido", titulo="Compartido (la sección que hoy se llama Grupos)",
    hoy=cap("grupos", "Sección Grupos de hoy"),
    hoy_nota="Cuenta bien la simplificación de deudas con un ejemplo real. Pero la app ya no dice «Grupos»: la pestaña es "
             "«Compartido», y la web no cuenta que se comparte con una persona o se divide una boleta sin crear nada.",
    anadir=["Compartir con una persona sin crear grupo.", "Dividir una boleta con foto, por igual o por línea.",
            "Saldar una parte o todo.", "Traer un grupo de Splitwise o Tricount.", "La palabra «gratis», bien visible."],
    quitar=["«Grupos» en el menú y en el rótulo de la sección: pasa a «Compartido»."],
    enfocar="Compartir no cuesta y no pide montar nada antes. El titular «¿Quién debe a quién? Yala lo sabe.» se queda.",
    alts=[
        alt("A", "Tres maneras de compartir", _comp_a,
            "Mismo titular y mismo ejemplo de deudas. Se suman tres tarjetas: una persona, una boleta, un grupo.",
            "Pequeño: tres tarjetas y cambiar el rótulo en menú, sección y dudas.",
            "9 claves por idioma. El ancla #grupos cambia a #compartido: hay que dejar un redireccionamiento.", rec=True),
        alt("B", "Divide esta boleta", _comp_b,
            "La sección es una boleta viva: el visitante toca quién consumió cada línea y ve cuánto pone cada uno.",
            "Grande: demo nueva con su cálculo y sus pruebas. Es la segunda demo de la página si el hero también lleva una.",
            "10 claves por idioma y una boleta de ejemplo por país."),
        alt("C", "La sección de hoy, con la puerta de entrada", _comp_c,
            "Solo se cambia el rótulo a «Compartido» y se añade una franja para quien viene de Splitwise o Tricount.",
            "Pequeño.", "4 claves por idioma."),
    ],
    reco="A ahora. B es la mejor demostración de toda la web, pero conviene hacerla después y solo si el hero no se queda con la calculadora (hero C).",
    decide=["Si el menú dice «Compartido» en vez de «Grupos».",
            "Si se nombra a Splitwise y Tricount en la web."],
)

# ───────────────────────── 5 · Bandeja y correo del banco
_fuentes = [("card", "Apple Pay", "Con un atajo, al pagar"), ("bell", "Aviso del banco", "Se lee en tu teléfono"),
            ("mail", "Correo del banco", "Reenvías el aviso"), ("image", "Captura o foto", "Desde el menú de compartir"),
            ("spark", "Tu IA", "Claude, ChatGPT o Grok"), ("mic", "Voz", "Lo dictas")]
_band_a = (
    '<span class="k">Bandeja ' + tag("new") + '</span><div class="d h2">Todo llega a un solo lugar. Tú confirmas.</div>'
    '<div class="g g-flow"><div class="col" style="gap:8px">'
    + "".join(f'<div class="fz">{ic(i, 16)}<span><b>{t}</b><span class="s">{d}</span></span></div>' for i, t, d in _fuentes)
    + '</div><div class="flecha">' + ic("arrow", 22) + '</div>'
    '<div class="card col" style="gap:8px"><div class="row" style="justify-content:space-between"><b>Bandeja de Entrada</b>'
    '<span class="s">3 pendientes</span></div>' + "".join(BANDEJA) +
    '<p class="s">La compra de Wong llegó dos veces, por Apple Pay y por el correo del banco. Yala la muestra una sola vez.</p></div></div>'
    '<p class="s">Nada entra a tus cuentas sin que lo confirmes. Yala no se conecta a tu banco ni lee tu correo: '
    'solo lo que tú le pasas. El correo del banco y Tu IA necesitan tu cuenta en la nube.</p>')


def _paso(n, titulo, texto):
    return f'<div class="col" style="gap:6px"><span class="pn">{n}</span><div class="h3">{titulo}</div><p class="s">{texto}</p></div>'


_band_b = (
    '<div class="panel teal"><span class="k">Correo del banco ' + tag("free") + '</span>'
    '<div class="d h2">Reenvía el aviso de tu banco. Yala lo anota.</div><div class="g g3" style="margin-top:22px">'
    + _paso(1, "Yala te da una dirección", '<span class="mono">auto+tucodigo@yalainbox.com</span>, solo tuya.')
    + _paso(2, "Reenvías los avisos", "Una regla en tu correo, una vez. Tu banco, Yape o Plin.")
    + _paso(3, "Llegan a tu Bandeja", "Con importe, comercio y categoría propuesta. Tú confirmas.")
    + '</div><p class="s" style="margin-top:18px">Yala no entra a tu correo ni a tu banco: lee solo lo que llega a esa dirección. '
    'Gratis, con tu cuenta en la nube.</p></div>')

_band_c = (
    '<span class="k">Bandeja ' + tag("new") + '</span><div class="d h2">La misma compra, una sola vez.</div>'
    '<div class="g g-flow"><div class="col" style="gap:8px">'
    '<div class="card">' + ar("card", GRIS, "Apple Pay · 9:41", "WONG SAN ISIDRO", "S/ 86.40") + '</div>'
    '<div class="card">' + ar("mail", GRIS, "Correo del banco · 9:42", "Consumo con tu tarjeta ··4821", "S/ 86.40") + '</div>'
    '</div><div class="flecha">' + ic("arrow", 22) + '</div><div class="col"><div class="card">' + BANDEJA[0] + '</div>'
    '<p class="lede">Pagaste una vez y llegaron dos avisos. Yala los une y te propone la categoría.</p></div></div>'
    '<p class="s">Si se equivoca, los separas con un toque. Nada entra a tus cuentas sin que lo confirmes.</p>')

BANDEJA_SEC = dict(
    id="bandeja", titulo="La Bandeja y el correo del banco",
    hoy='<div class="vacio">Hoy la web no tiene esta sección. La Bandeja y el correo del banco solo se nombran en la Política de Privacidad.</div>',
    hoy_nota="Es lo más nuevo de la 2.3 y lo que más cambia el uso diario: el gasto llega como borrador desde Apple Pay, "
             "un aviso, un correo reenviado, una captura o tu IA, y la persona solo confirma.",
    anadir=["Un bloque propio en la portada y una página por función.",
            "La frase que quita el miedo: no entramos a tu banco ni a tu correo."],
    quitar=["En Privacidad, «Importas tú, cuando quieras, desde un archivo»: ya no es la única forma."],
    enfocar="Un solo lugar donde cae todo, y tú confirmas. Sin prometer que es automático de fábrica: Apple Pay y el correo se configuran una vez.",
    alts=[
        alt("A", "Todo llega a un solo lugar", _band_a,
            "Seis orígenes a la izquierda, la Bandeja a la derecha con tres borradores. Uno llegó por dos vías y se ve una vez.",
            "Mediano: bloque nuevo y una captura real de la Bandeja.",
            "16 claves por idioma. Yape y Plin se cambian por la billetera de cada país, como hoy en las dudas.", rec=True),
        alt("B", "Reenvía y listo", _band_b,
            "El protagonista es el correo del banco, explicado en tres pasos. El resto de orígenes queda para la página de la función.",
            "Pequeño.", "8 claves por idioma. La dirección de ejemplo no se traduce."),
        alt("C", "La misma compra, una sola vez", _band_c,
            "Se enseña el momento en que dos avisos de la misma compra se vuelven una sola fila.",
            "Pequeño. Emparejar y sugerir está en el plan de la 2.3.1: publícalo cuando esa versión esté en la App Store.",
            "6 claves por idioma."),
    ],
    reco="A en la portada, y los tres pasos de B dentro de la página «Correo del banco». C es el mejor ejemplo, pero depende de la 2.3.1.",
    decide=["Si la Bandeja tiene bloque propio en la portada.",
            "Cuándo se puede anunciar que Yala une la misma compra: hoy o al salir la 2.3.1."],
)

# ───────────────────────── 6 · Precios
GRATIS = ["Anotar a mano, con atajos de Siri y widgets", "4 cuentas y 3 presupuestos con alertas",
          "Compartido completo: personas, boletas y grupos", "Correo del banco y Tu IA", "Importar y exportar en CSV o Excel",
          "Más de 50 divisas", "5 notas de voz y 5 fotos para probar"]
PRO = ["Dictar tus gastos", "Leer recibos, capturas y PDF", "Yala IA, tu asistente", "Resúmenes de tu mes con IA",
       "Cuentas sin límite", "Presupuestos sin límite", "Temas Pro", "Íconos premium"]
_precio_pro = ('<div class="row" style="justify-content:space-between;align-items:baseline"><div class="h3">Yala Pro</div>'
               '<span class="d" style="font-size:30px">S/ 12.90<span class="s"> /mes</span></span></div>'
               '<span class="s">o S/ 99.90 al año</span>')
_precio_free = ('<div class="row" style="justify-content:space-between;align-items:baseline"><div class="h3">Yala Gratis</div>'
                '<span class="d" style="font-size:30px">Gratis</span></div>')
_pre_a = (
    '<span class="k">Planes</span><div class="d h2">Empieza gratis. Pasa a Pro si lo necesitas.</div><div class="g g2">'
    '<div class="panel surf col">' + _precio_free + lista(GRATIS) + '</div>'
    '<div class="panel indigo col">' + _precio_pro + '<span class="s">Todo lo de Gratis, más:</span>' + lista(PRO) +
    '<p class="s">1 mes de prueba gratis. Si dejas Pro, conservas todos tus datos: solo se apagan las funciones Pro.</p></div></div>')

_filas = [("Anotar a mano, atajos de Siri y widgets", "Sí", "Sí"), ("Compartido: personas, boletas y grupos", "Sí", "Sí"),
          ("Correo del banco y Tu IA", "Sí", "Sí"), ("Importar y exportar", "Sí", "Sí"), ("Cuentas", "4", "Sin límite"),
          ("Presupuestos con alertas", "3", "Sin límite"), ("Voz", "5 de prueba", "Sí"), ("Foto, capturas y PDF", "5 de prueba", "Sí"),
          ("Yala IA y resúmenes con IA", "—", "Sí"), ("Temas Pro e íconos premium", "—", "Sí")]
_pre_b = (
    '<span class="k">Planes</span><div class="d h2">Qué viene en cada plan, línea por línea.</div>'
    '<div class="tw"><table class="tbl"><thead><tr><th></th><th>Gratis</th><th>Pro · S/ 12.90 al mes</th></tr></thead><tbody>'
    + "".join(f'<tr><td>{a}</td><td>{b}</td><td>{c}</td></tr>' for a, b, c in _filas)
    + '</tbody></table></div><p class="s">Pro: S/ 12.90 al mes o S/ 99.90 al año, con 1 mes de prueba gratis. '
    'Si lo dejas, conservas todos tus datos.</p>')

_pre_c = (
    '<span class="k">Planes</span><div class="d h2">Empieza gratis. Pasa a Pro si lo necesitas.</div><div class="g g2">'
    '<div class="panel surf col">' + _precio_free +
    '<p class="s">Anotar, 4 cuentas, 3 presupuestos, Compartido completo, correo del banco, Tu IA, widgets, más de 50 divisas, importar y exportar.</p></div>'
    '<div class="panel indigo col">' + _precio_pro +
    '<p class="s">Todo lo de Gratis, más: voz · foto, capturas y PDF · Yala IA · resúmenes con IA · cuentas y presupuestos sin límite · temas e íconos Pro.</p>'
    '<p class="s">1 mes de prueba gratis. Si dejas Pro, conservas todos tus datos.</p></div></div>'
    '<p class="s" style="margin-top:12px">' + ic("arrow", 12) + ' Ver la comparación completa</p>')

PRECIOS = dict(
    id="precios", titulo="Precios: Gratis y Pro",
    hoy=cap("planes", "Sección Planes de hoy"),
    hoy_nota="Dos tarjetas con un párrafo cada una. La de Pro promete «reportes avanzados» y «funciones nuevas antes que nadie», "
             "que la app no tiene. Lo mismo se repite en dos textos de la página de ayuda. Y no dice que Compartido es gratis.",
    anadir=["Las ocho puertas reales de Pro: voz, foto y PDF, Yala IA, resúmenes con IA, cuentas, presupuestos, temas e íconos.",
            "En Gratis: Compartido completo, correo del banco, Tu IA y el límite de 3 presupuestos.",
            "Las 5 notas de voz y 5 fotos de prueba."],
    quitar=["«Reportes avanzados» (portada y dos textos de ayuda).", "«Funciones nuevas antes que nadie».",
            "Las tres claves sin uso que prometían lo mismo más «soporte prioritario»."],
    enfocar="Que nadie descubra después de pagar que algo no existía, ni antes de pagar que algo era gratis.",
    alts=[
        alt("A", "Las ocho puertas", _pre_a,
            "Dos tarjetas con lista. Gratis dice todo lo que incluye; Pro lista sus ocho funciones, una por línea.",
            "Pequeño. Resuelve el ticket de promesas de más.",
            "15 claves por idioma; se retiran 11. Los precios por país no cambian: hoy ya son un texto por idioma.", rec=True),
        alt("B", "Tabla línea por línea", _pre_b,
            "Una tabla de diez filas con lo que trae cada plan y sus límites.",
            "Pequeño. En el teléfono la tabla necesita su propio desplazamiento lateral o apilarse.",
            "13 claves por idioma."),
        alt("C", "Como hoy, corregido", _pre_c,
            "Mismo diseño de hoy. Solo cambian los dos párrafos y se añade un enlace a una comparación completa en su página.",
            "Mínimo: es un cambio de textos. Puede salir como arreglo urgente.",
            "2 claves cambiadas por idioma, más las 2 de ayuda."),
    ],
    reco="A. Y aplicar ya el cambio de textos de C como arreglo, sin esperar al resto: es una promesa incumplida que está publicada.",
    decide=["Si «funciones nuevas antes que nadie» y «soporte prioritario» son promesas reales o se quitan.",
            "Confirmar que S/ 12.90 al mes y S/ 99.90 al año siguen siendo los precios de la App Store en Perú: no lo pude medir desde el repo.",
            "Si se dice «3 presupuestos» en el plan gratis de la portada (hoy solo lo dice una página interior)."],
)

SECCIONES_A = [HILO, HERO, FUNCIONES, IA, COMPARTIDO, BANDEJA_SEC, PRECIOS]
