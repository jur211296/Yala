"""Los lugares nuevos de la segunda vuelta (además de la bienvenida, que está en lugares.py).

Coordenadas en puntos del iPhone 17 Pro (402 × 874), medidas sobre las capturas de ../img/.
"""
from formas import NOMBRE, chispa_svg, demo, insignia, mascota
from piezas import E, bb, chip, ins, inl, linea, m, tapa
import overlays as O


def cargar(L, OSC):
    # ---------------------------------------------------------------- Llegar
    L(id="primeros-pasos", etapa="llegar", t="Primeros pasos", estado="ayuda", img="n02-primeros-pasos.jpg", ov=O.primeros_pasos,
      hoy="El mazo de Primeros pasos en el Panel: «Siete pasos cortos para dejar Yala a tu medida».",
      muestra="Yala IA acompaña el mazo desde la esquina de cada tarjeta y dice en una línea para qué sirve el paso.",
      dice="«Con tus cuentas, sé de dónde sale cada gasto.» Una línea por paso, nunca un párrafo.",
      sale="En cada paso del mazo, la primera vez que lo ves.",
      calla="Si saltas un paso, no insiste. Al terminar el mazo, una sola vez «Listo».",
      valor="La primera vuelta la dejaba fuera de Primeros pasos; con Yala IA como cara, el que te enseña la app es el mismo que luego te ayuda.",
      mejor="Gota: acompaña sin parecer una alcancía de banco dando instrucciones.")
    L(id="permiso-avisos", etapa="llegar", t="Permiso de avisos", estado="permiso", hoy_mock=O.permiso_hoy, mock=O.permiso_prop,
      hoy="El paso que pide permiso para mandarte avisos (dibujado: el diálogo de iOS no se captura con datos de prueba).",
      muestra="Antes del diálogo del sistema, Yala IA explica qué avisos mandará y cuáles no.",
      dice="«Te aviso cuando un presupuesto se acerque al límite o llegue un gasto del banco. Nada de publicidad.»",
      sale="Justo antes del diálogo de permisos de iOS.",
      calla="Si dices «Ahora no», no lo vuelve a pedir en 30 días. Sin flechas señalando «Permitir».",
      valor="Un permiso con contexto se acepta más y se lamenta menos. Ver la referencia de Duolingo (tomamos) y la de Cleo (evitamos).",
      mejor="Las dos. La Moneda con campana se lee como «cobro»; la Gota, como recordatorio.")
    L(id="avisos-banco", etapa="llegar", t="Avisos de banco", estado="ayuda", foco=["IA"], hoy_mock=O.banco_hoy, mock=O.banco_prop,
      hoy="La guía para reenviar los correos del banco a Yala (dibujada: se llega a ella por Ajustes › Integraciones).",
      muestra="Yala IA explica qué hace con los correos del banco: los lee, arma un borrador y te lo deja en la Bandeja.",
      dice="«Leo los correos de tu banco y te dejo cada gasto listo en la Bandeja. No muevo dinero ni guardo tus claves.»",
      sale="En la guía de avisos de banco, arriba de los pasos.",
      calla="Cuando terminas de configurar.",
      valor="Es trabajo de la IA: tiene que tener su cara. Y decir lo que no hace da confianza (referencia de Cleo, sin su tono).",
      mejor="Gota: «una moneda que lee tu correo» suena a banco espiando; la Gota, a ayudante.")

    # ---------------------------------------------------------------- Registrar
    L(id="voz", etapa="registrar", t="Registro por voz o texto", estado="escucha", foco=["IA"], img="n05-voz.jpg", ov=O.voz,
      hoy="La hoja de registro por voz con lo que entendió Yala IA.",
      muestra="Mientras dictas, Yala IA escucha (ondas). Al terminar, piensa y presenta lo que entendió, con la chispa.",
      dice="«Entendí: Pizzería Toscana, S/ 48, Comidas. ¿Lo guardo?»",
      sale="Cada vez que registras por voz o escribiendo una frase.",
      calla="Al guardar o descartar. No comenta el gasto.",
      valor="La voz es IA pura: aquí Yala IA tiene que verse trabajar.",
      mejor="Gota: con ondas al lado parece que escucha. La Moneda parece un lector de tarjetas.")
    L(id="borradores-ia", etapa="registrar", t="Borradores de la IA en la Bandeja", estado="creado", foco=["IA"], img="n06-borradores-ia.jpg", ov=O.borradores_ia,
      hoy="La Bandeja con borradores que llegaron de una IA, con el filtro «De tu IA».",
      muestra="Cada borrador que preparó Yala IA lleva la insignia con la chispa; arriba, Yala IA dice cuántos hay listos.",
      dice="«Te dejé 2 borradores listos. Revísalos y guárdalos con un toque.»",
      sale="Cuando hay borradores preparados por la IA.",
      calla="Cuando la Bandeja queda al día (pasa al lugar «Bandeja al día»).",
      valor="Distinguir «lo escribí yo» de «lo preparó la IA» es justo lo que pediste: que toda la IA se note.",
      mejor="Gota: a 18 pt se reconoce por la silueta. La Moneda se confunde con un icono de precio.")

    # ---------------------------------------------------------------- Yala IA
    L(id="chat", etapa="ia", t="El chat de Yala IA", estado="reposo", foco=["IA"], img="n07-chat.jpg", ov=O.chat,
      hoy="El chat de Yala IA vacío, con tres sugerencias.",
      muestra="Yala IA grande en el chat vacío, saludando, y como avatar al lado de cada respuesta.",
      dice="«¿En qué te ayudo? Puedo registrar, buscar y explicarte tus números.»",
      sale="Siempre en el chat: es su casa.",
      calla="Nunca se calla aquí, pero no se anima en cada mensaje: solo al pensar.",
      valor="El chat es la cara más directa de la IA. Ver referencias de Lemonade y Alipay: el personaje es el asistente.",
      mejor="Gota: como avatar al lado de un texto, una gota se lee como «alguien»; una moneda, como «saldo».")
    L(id="chat-propone", etapa="ia", t="Yala IA propone registros", estado="propone", foco=["IA"], img="n08-chat-propone.jpg", ov=O.chat_propone,
      hoy="El chat con una respuesta que propone dos registros.",
      muestra="La propuesta llega con Yala IA en «Propone» y la chispa en cada registro propuesto.",
      dice="«Te propongo dos registros. Revísalos antes de guardar.»",
      sale="Cuando Yala IA propone guardar algo.", calla="Al aceptar, editar o descartar.",
      valor="Deja claro que la IA propone y tú decides.",
      mejor="Gota.")
    L(id="crear-asistente", etapa="ia", t="Crear con el asistente", estado="propone", foco=["IA", "PRO"], img="n09-presupuestos-ia.jpg", ov=O.crear_asistente,
      hoy="Planificación con la tarjeta «Presupuestos para ti», que propone la IA.",
      muestra="Yala IA guía la creación en pasos cortos y firma la propuesta. Sirve igual para metas, recordatorios y grupos creados con Yala IA.",
      dice="«Con lo que gastas, te propongo S/ 900 al mes para Comidas. Puedes cambiarlo.»",
      sale="Cada vez que creas algo con el asistente.", calla="Al guardar: queda la chispa en lo creado.",
      valor="Lo que crea la IA es lo más visible de la IA: aquí tiene que estar entera.",
      mejor="Gota. La Moneda junto a cifras propuestas se lee como «te cobro».")
    L(id="estadisticas-ia", etapa="entender", t="Estadísticas con Yala IA", estado="pensando", foco=["IA"], img="n10-estadisticas-ia.jpg", ov=O.estadisticas_ia,
      hoy="Estadísticas con los textos que escribe la IA sobre tu mes.",
      muestra="Los textos que escribe la IA llevan su cara y la chispa, para separarlos de las cifras que calcula Yala.",
      dice="El texto de la IA de hoy, firmado por Yala IA.",
      sale="En cada texto escrito por la IA.", calla="Las cifras y gráficos no llevan mascota: los calcula Yala, no la IA.",
      valor="Separa lo calculado de lo interpretado: si algo suena raro, sabes que lo dijo la IA.",
      mejor="Gota, por tamaño: es una firma chica junto a un párrafo.")

    # ---------------------------------------------------------------- Entender
    L(id="hitos", etapa="entender", t="Celebraciones e hitos", estado="hito", img="n11-hito.jpg", ov=O.hito,
      hoy="La hoja «¡10 registros!» que sale al llegar a un hito.",
      muestra="Yala IA celebra corto, en la hoja de hito: salta una vez y se queda quieta.",
      dice="«30 días seguidos registrando.» Sin «¡increíble!» ni comparaciones.",
      sale="Una vez por hito.", calla="Sin confeti a pantalla completa, sin sonido.",
      valor="Celebrar poco (referencia de Finch en la primera vuelta) sostiene el tono adulto.",
      mejor="Las dos; la Moneda aquí parece un premio de juego.")

    # ---------------------------------------------------------------- PRO
    L(id="oferta-pro", etapa="pro", t="La oferta de Yala Pro", estado="pro", foco=["PRO"], img="n12-oferta-pro.jpg", ov=O.oferta_pro,
      hoy="La oferta de prueba de Yala Pro.",
      muestra="Yala IA con su insignia Pro presenta la oferta y promete avisar antes de que termine la prueba.",
      dice="«Te aviso 2 días antes de que termine la prueba.»",
      sale="Donde hoy sale la oferta.", calla="En la hoja de cobro de Apple y al cancelar, nunca.",
      valor="Pro tiene cara y una promesa clara; sin cuenta atrás (referencias de Duolingo: tomamos el aviso, evitamos la cuenta atrás).",
      mejor="Gota: Moneda + «Pro» se lee como «paga».")
    L(id="funcion-pro", etapa="pro", t="Una función Pro", estado="pro", foco=["PRO"], img="n13-funcion-pro.jpg", ov=O.funcion_pro,
      hoy="La hoja «Apuntar hablando es de Yala Pro» al dictar sin Pro.",
      muestra="Junto a la función, la insignia Pro con la mascota diminuta. Al tocarla, Yala IA explica qué hace la función, una vez.",
      dice="«Esto es parte de Yala Pro: …» con lo que hace esa función, no con lo que te pierdes.",
      sale="Al tocar una función Pro sin Pro.", calla="La segunda vez solo queda la insignia.",
      valor="Lo Pro se reconoce igual en toda la app, sin candados grises ni presión.",
      mejor="Gota, por tamaño y por tono.")

    # ---------------------------------------------------------------- Grupos
    L(id="grupos-inicio", etapa="grupos", t="Grupos: empezar", estado="ayuda", foco=["Grupos"], img="n14-grupos-inicio.jpg", ov=O.grupos_inicio,
      hoy="La pantalla que explica Grupos antes del primer grupo.",
      muestra="Yala IA explica Grupos en una línea y ofrece crear el primero.",
      dice="«Divide gastos con quien quieras. Yo llevo la cuenta; nadie tiene que hacer números.»",
      sale="Hasta crear el primer grupo.", calla="Con un grupo creado.",
      valor="Grupos es el gancho (decisión del 14-nov): ahí la mascota tiene que estar desde la puerta.",
      mejor="Gota: neutral. La Moneda pone el dinero por delante justo donde incomoda.")
    L(id="grupo-creado", etapa="grupos", t="Grupo creado e invitar", estado="invita", foco=["Grupos"], img="n15-grupo-creado.jpg", ov=O.grupo_creado,
      hoy="La hoja «está listo» del primer grupo.",
      muestra="Yala IA con el sobre: prepara la invitación y dice qué verá quien la abra.",
      dice="«Listo. Te preparo el enlace; quien lo abra entra al grupo.»",
      sale="Al crear un grupo.", calla="Al enviar o cerrar.",
      valor="Invitar es el paso que más se abandona; una línea clara ayuda.",
      mejor="Las dos; la Gota es más amable para quien recibe la invitación.")
    L(id="grupo-saldos", etapa="grupos", t="Saldos del grupo", estado="grupo", foco=["Grupos"], img="n16-grupo-saldos.jpg", ov=O.grupo_saldos,
      hoy="Compartido: los grupos con lo que te deben y lo que debes.",
      muestra="Arriba de los saldos, Yala IA con la balanza resume quién recibe y quién pone, con verbos neutros.",
      dice="«En total recibes S/ 490.81. Tú pones S/ 40 en Piso compartido.» Dentro de un grupo, lo mismo por persona: «Ana recibe S/ 40».",
      sale="Al abrir un grupo con saldos pendientes.", calla="Nunca señala a una persona sola ni usa rojo. Con «Ocultar montos», sin cifras.",
      valor="Cuenta sin tomar partido: lo que más cuesta en una app de gastos compartidos (referencia de Splitwise).",
      mejor="Gota, claramente: una moneda con balanza parece un juez cobrando.")
    L(id="grupo-saldar", etapa="grupos", t="Saldar cuentas", estado="saldado", foco=["Grupos"], img="n17-grupo-saldar.jpg", ov=O.grupo_saldar,
      hoy="Los saldos de un grupo con un pago por confirmar.",
      muestra="Al confirmar el último pago, Yala IA dice «Cuentas claras» una vez.",
      dice="«Cuentas claras: nadie debe nada en Viaje a Cusco.»",
      sale="Cuando el grupo queda en cero.", calla="Una vez por saldo.",
      valor="Cierra el ciclo con una buena sensación para todos, no solo para quien cobra.",
      mejor="Las dos.")

    # ---------------------------------------------------------------- En cualquier pantalla
    L(id="carga", etapa="siempre", t="Carga y sincronización", estado="sincroniza", img="n18-carga.jpg", ov=O.carga,
      hoy="El Panel mientras carga: tarjetas en esqueleto.",
      muestra="Si la carga tarda más de 2 s, Yala IA aparece pequeña con el giro de sincronizar. Si pasa de 10 s, explica por qué.",
      dice="Nada al principio. Pasados 10 s: «Traigo tus datos de iCloud; puede tardar un poco.»",
      sale="Solo si la carga tarda.", calla="En cargas cortas no aparece: el esqueleto basta.",
      valor="Una espera larga explicada no parece un cuelgue.",
      mejor="Las dos.")

    # ---------------------------------------------------------------- Fuera de la app
    L(id="push", etapa="fuera", t="Avisos push", estado="cerca", foco=["IA"], hoy_mock=O.push_hoy, mock=O.push_prop,
      hoy="Avisos de Yala en la pantalla bloqueada (dibujados: el simulador no acepta avisos de prueba sin permiso).",
      muestra="Los avisos los firma «Yala IA» cuando los escribe la IA (borradores listos, resumen), y «Yala» cuando son del sistema (presupuesto). El icono es el de la app: iOS no deja cambiarlo por aviso.",
      dice="«Yala IA: Te dejé 2 borradores listos en la Bandeja.»",
      sale="Con cada aviso que escribe la IA.", calla="En los avisos de dinero con «Ocultar montos», sin cifras.",
      valor="El nombre en el aviso es la única forma de que la IA esté presente fuera de la app.",
      mejor="No aplica: el aviso no lleva dibujo propio, solo el nombre.")
    L(id="live", etapa="fuera", t="Live Activity", estado="escucha", foco=["IA"], img="n20-live.jpg", ov=O.live,
      hoy="La Live Activity del dictado por voz en la pantalla bloqueada.",
      muestra="En las Live Activities de la IA (dictado por voz, importación), la mascota pequeña a la izquierda, en el estado que toque.",
      dice="Lo que dice hoy la Live Activity; la mascota solo pone la cara.",
      sale="Mientras la IA trabaja en segundo plano.", calla="En las Live Activities de pagos y presupuestos no aparece.",
      valor="Es «algo que pasa ahora» hecho por la IA: ahí sí aporta (la primera vuelta decía que no porque la mascota no era la IA).",
      mejor="Gota: en la isla dinámica, a 24 pt, la Moneda se pierde.",
      rec="A")
    L(id="widget", etapa="fuera", t="Widget", estado="reposo", foco=["IA"], hoy_mock=O.widget_hoy, mock=O.widget_prop,
      hoy="El widget pequeño de Yala (sin captura: se dibuja con su diseño de hoy).",
      muestra="El widget pequeño con Yala IA y una frase del día escrita por la IA; con las rachas de la 2.5, los días seguidos.",
      dice="«Hoy van 3 gastos. Comidas, en 62 %.» Con «Ocultar montos», sin cifras.",
      sale="Siempre que tengas el widget.", calla="De noche (de 23:00 a 6:00) muestra la cara dormida y nada más.",
      valor="Lleva a Yala IA a la pantalla de inicio sin abrir la app.",
      mejor="Gota: a tamaño de widget, la silueta de gota se reconoce de lejos.",
      ops=[("A", "Sí, en la primera versión"), ("B", "Después, con las rachas de la 2.5"), ("C", "Aquí no")], rec="B",
      por_que="Sin rachas, el widget no tiene mucho que contar todavía. Con Yala IA como la IA, puede decir una frase del día; si quieres más presencia ya, elige A.")
