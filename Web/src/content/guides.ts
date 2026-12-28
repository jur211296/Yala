// Guías paso a paso (rediseño de diciembre de 2026): las funciones con más pasos, en video corto y en PDF.
// Qué guías hay, en qué orden y por qué: docs/web-renovacion-2026-12/tutoriales.md.
// Solo en español por ahora: el video y las capturas del PDF se graban por idioma.
// Los pasos usan los nombres de los botones tal como los escribe la app (2.4).
// Las cuatro que la app también tiene van paso a paso con ella: el paso 4 de la página es el «4 de 9» de Yala.

export interface GuideStep { title: string; text: string }

export interface Guide {
  slug: string;
  title: string;
  /** <title> y descripción de la página. */
  metaTitle: string;
  description: string;
  lede: string;
  /** Cuánto dura el video y cuánto toma hacerlo. */
  length: string;
  plan: string;
  steps: GuideStep[];
  notes: string[];
  /** Página de la función, para quien quiere el porqué y no los pasos. */
  feature: string;
  /** Carpeta del material de la guía en docs/web-renovacion-2026-12/video-fuente/guias/. */
  source: string;
  /** La guía de la app (`IntegracionGuiaCatalogo`): a qué paso de Yala, contando desde 1, corresponde cada paso de esta
   *  página. Desde la 2.4 se numeran igual, y `GuiasWebEnlaceTests` lo comprueba. Sin guía en la app, se omite: el QR lleva a esta
   *  página en el teléfono. */
  appSteps?: number[];
  /** Sin video, la página enseña esta captura de `public/media/v4` (sigue el tema). */
  still?: string;
}

export const GUIDES_DIR = '/guias';

export const guides: Guide[] = [
  {
    slug: 'dividir-una-boleta',
    title: 'Dividir una boleta',
    metaTitle: 'Guía: dividir una boleta con Yala, paso a paso',
    description: 'Cómo dividir la cuenta de un restaurante con Yala: una foto de la boleta, quién consumió qué y cuánto pone cada uno. En video y en PDF.',
    lede: 'La cena de hoy, repartida en un minuto. No hace falta crear un grupo ni que los demás tengan Yala.',
    length: 'Un minuto',
    plan: 'Gratis',
    steps: [
      { title: 'Abre «Dividir una boleta»', text: 'Está en la pestaña Compartido. Elige «Fotos» para tomarla o buscarla, o «Archivo» si la tienes en PDF.' },
      { title: 'Carga la foto de la boleta', text: 'Yala la lee cuando tocas «Repartir». Si te equivocaste de foto, toca «Otra foto».' },
      { title: 'Di entre quiénes', text: 'Tú ya estás. Suma a los demás escribiendo su nombre, tengan Yala o no.' },
      { title: 'Elige cómo dividir y toca «Repartir»', text: '«Por igual» reparte todo entre todos. «Personalizado» te deja decidir gasto por gasto: toca quién paga cada uno para cambiarlo. Aquí también va la propina.' },
      { title: 'Mira cuánto le toca a cada uno', text: 'Toca «Ver cuánto le toca a cada uno»: sale la parte de cada persona y cuánto te deben. Arriba puedes cambiar quién pagó.' },
      { title: 'Comparte la imagen del reparto', text: 'Elige el diseño y si va solo el resumen o con detalle, y mándala por donde quieras.' },
      { title: 'Registra tu parte', text: 'Con «Registrar mi parte» queda como un gasto tuyo; con «mándala a la Bandeja» la revisas después. Lo de los demás no entra en tus registros.' },
    ],
    notes: [
      'Si la boleta no se lee bien, escribes el total y se reparte por igual.',
      'También puedes escribir o dictar cómo dividirlo, por ejemplo «Carla paga lo suyo y el resto entre todos», y Yala lo arma.',
      'En el plan gratis lees hasta 5 boletas con foto al día.',
    ],
    feature: '/funciones/dividir-una-boleta/',
    source: 'boleta',
  },
  {
    slug: 'la-bandeja',
    title: 'La Bandeja: revisar y guardar',
    metaTitle: 'Guía: revisar y guardar lo que llegó a tu Bandeja de Yala',
    description: 'Cómo revisar los gastos que llegaron solos a la Bandeja de Yala, completar el que le falta la categoría y guardarlos de un toque. En video y en PDF.',
    lede: 'Lo que Yala apuntó por ti te espera aquí. Lo revisas, completas lo que falte y lo guardas. Antes de eso, nada entra a tus cuentas.',
    length: 'Medio minuto',
    plan: 'Gratis',
    steps: [
      { title: 'Abre la Bandeja', text: 'Desde el Panel, con el ícono de arriba a la izquierda. El número dice cuántos borradores te esperan.' },
      { title: 'Abre un borrador', text: 'Cada uno dice de dónde vino. Si la misma compra llegó por Apple Pay y por el correo del banco, Yala la junta; si no era la misma, toca «Separar».' },
      { title: 'Completa lo que falta', text: 'Si al borrador le falta la categoría, tócala y elige. Arriba salen las que usaste hace poco.' },
      { title: 'Guarda', text: 'El gasto pasa a tus registros. Si prefieres decidir más tarde, toca «Dejar para después».' },
      { title: 'Guarda los listos de una vez', text: 'De vuelta en la Bandeja, toca «Guardar los 2 listos» (o los que haya) y confirma: pasan a tus registros los que tienen todo. Los que les falta algo se quedan esperando.' },
    ],
    notes: [
      'La pestaña «De tu IA» junta lo que dejaron Claude, ChatGPT o Grok.',
      'Lo que no quieres guardar se archiva y no cuenta en tus números.',
      'A la Bandeja llega lo de Apple Pay, el aviso y el correo del banco, tu IA, las capturas y la voz.',
    ],
    feature: '/funciones/bandeja/',
    source: 'bandeja',
  },
  {
    slug: 'correos',
    title: 'Correos por reenvío',
    metaTitle: 'Guía: reenviar los avisos de tu banco a Yala, paso a paso',
    description: 'Cómo hacer que los avisos de consumo de tu banco lleguen solos a tu Bandeja de Yala: tu dirección de Yala y un filtro en Gmail, Outlook o iCloud Mail. Paso a paso y en PDF.',
    lede: 'Se hace una sola vez y toma unos minutos. Después, cada aviso de tu banco llega a tu Bandeja como borrador.',
    length: 'Unos minutos, una sola vez',
    plan: 'Gratis, con tu cuenta de Yala',
    steps: [
      { title: 'Elige qué correos quieres que lea Yala', text: 'En la app, ve a Ajustes, «Integraciones», «Correos», y toca «Empezar». Abre un correo de cada remitente (tu banco, Rappi, Uber) y mira quién lo manda, en «De»: esa dirección la vas a necesitar.' },
      { title: 'Di qué correo usas', text: 'Gmail, Outlook o iCloud Mail. Yala te muestra los pasos del tuyo; aquí van los de Gmail.' },
      { title: 'Copia tu dirección de Yala', text: 'Es solo tuya. Toca «Copiar dirección»: queda guardada para pegarla en tu correo.' },
      { title: 'Abre Gmail en versión de escritorio', text: 'Solo la primera vez. En Safari abre mail.google.com, toca el botón de menú de la barra de direcciones, «Ajustes del sitio web…» y activa «Usar versión de escritorio». También puedes hacerlo en la computadora: toca «Mandarme el enlace».' },
      { title: 'Agrega tu dirección de Yala', text: 'Escribe tu Gmail en la guía y toca «Abrir Gmail»: se abre en «Reenvío y correo POP/IMAP». Toca «Agregar una dirección de reenvío», pega tu dirección y toca «Siguiente», «Continuar» y «Aceptar».' },
      { title: 'Confirma el reenvío', text: 'Gmail le manda a Yala un correo para confirmar y Yala lo busca solo. Cuando llegue, toca «Confirmar en Gmail» y confirma ahí.' },
      { title: 'Crea un filtro por cada remitente', text: 'En Gmail toca «Mostrar opciones de búsqueda», escribe en «De» la dirección del remitente y toca «Crear filtro». Marca «Reenviarlo a», elige tu dirección de Yala y toca «Crear filtro». Repite con cada uno.' },
      { title: 'Pruébalo', text: 'Toca «Listo, a probar» y reenvía a tu dirección de Yala un recibo viejo de Rappi o un aviso de tu banco. Cuando llega, Yala te lo enseña y queda en tu Bandeja para que lo guardes.' },
    ],
    notes: [
      'En Gmail no elijas «Reenviar una copia del correo entrante»: eso mandaría todo tu correo. Solo el filtro de tu banco.',
      'Yala lee cada aviso para sacar el registro y no guarda el correo.',
      'Si pasa un día y no llega nada, revisa que el filtro use la misma dirección que aparece en «De».',
    ],
    feature: '/funciones/correo-del-banco/',
    source: 'correo-banco',
    appSteps: [1, 2, 3, 4, 5, 6, 7, 8],
  },
  {
    slug: 'apple-pay',
    title: 'Apple Pay: que el pago llegue solo',
    metaTitle: 'Guía: registrar tus pagos con Apple Pay en Yala, paso a paso',
    description: 'Cómo hacer que cada pago con Apple Pay deje su borrador en la Bandeja de Yala: una automatización en la app Atajos que se configura una sola vez. Paso a paso y en PDF.',
    lede: 'Se configura una sola vez, en la app Atajos de tu iPhone. Desde ahí, cada pago con Apple Pay te espera en la Bandeja.',
    length: 'Unos minutos, una sola vez',
    plan: 'Gratis',
    steps: [
      { title: 'Abre la app Atajos y toca +', text: 'En Yala, ve a Ajustes, «Integraciones», «Apple Pay», y toca «Empezar». Después abre Atajos, que ya viene en tu iPhone: el + está abajo, al centro.' },
      { title: 'Elige «Cartera»', text: 'En la hoja de abajo, toca la pestaña «Automatización» y elige «Cartera». Marca las tarjetas que usas.' },
      { title: 'Añade la acción de Yala', text: 'En el buscador, escribe «Yala» y toca «Registrar pago de Apple Pay».' },
      { title: 'Pasa el monto', text: 'Toca «Cantidad», elige «Entrada de atajo» y luego «Cantidad».' },
      { title: 'Pasa el comercio y guarda', text: 'Toca «Comercio», elige «Entrada de atajo» y luego «Comercio». Si ves «Mostrar al ejecutar», apágalo. Toca ‹ para guardar.' },
      { title: 'Dile con qué tarjeta pagaste (puedes saltarlo)', text: 'En la acción de Yala, toca «Mostrar más» y en «Tarjeta» elige la variable «Tarjeta».' },
      { title: 'Paga con Apple Pay', text: 'Vuelve a Yala, toca «Listo, a probar» y paga algo: un café basta. El gasto llega a tu Bandeja con el monto y el comercio. Lo revisas y lo guardas.' },
    ],
    notes: [
      'La app te lleva por estos mismos pasos en Ajustes, «Integraciones», «Apple Pay», y guarda tu avance.',
      'Si el mismo pago llega también por el correo del banco, lo ves una sola vez.',
    ],
    feature: '/funciones/bandeja/',
    source: 'apple-pay',
    appSteps: [1, 2, 3, 4, 5, 6, 7],
  },
  {
    slug: 'avisos-de-apps',
    title: 'Avisos de apps: de la notificación a tu Bandeja',
    metaTitle: 'Guía: que las notificaciones de tu banco se anoten solas en Yala',
    description: 'Cómo hacer que la notificación que te manda tu banco con cada compra deje un borrador en la Bandeja de Yala, con una automatización de la app Atajos. Paso a paso y en PDF.',
    lede: 'Yape, tu banco u otra app te avisa de cada pago con una notificación. Una automatización de Atajos se la pasa a Yala y el gasto te espera en la Bandeja.',
    length: 'Unos 3 minutos, una vez por cada app',
    plan: 'Gratis',
    steps: [
      { title: 'Elige la app que te avisa', text: 'En Yala, ve a Ajustes, «Integraciones», «Avisos de apps», y toca «Empezar». Elige Yape, tu banco u otra app. Después puedes sumar más.' },
      { title: 'Deja que se vea el texto del aviso', text: 'En los Ajustes del iPhone, toca «Notificaciones», luego la app que elegiste, «Previsualización», y elige «Siempre». Así el aviso trae el monto aunque el iPhone esté bloqueado.' },
      { title: 'Abre la app Atajos y toca +', text: 'Atajos ya viene en tu iPhone. El + está abajo, al centro. Se abre «Nuevo atajo».' },
      { title: 'Elige «Notificación»', text: 'En la hoja de abajo, toca la pestaña «Automatización». Baja hasta «Apps» y toca «Notificación».' },
      { title: 'Elige la app en el aviso', text: 'En el bloque de arriba, toca «App» y elige la misma app. No pongas ningún filtro.' },
      { title: 'Añade la acción de Yala', text: 'En el buscador de la hoja, escribe «Yala» y toca «Registrar movimiento desde texto». Queda debajo de la notificación.' },
      { title: 'Elige qué texto leer', text: 'Toca «Texto», luego «Seleccionar variable», y elige «Notificación».' },
      { title: 'Dile qué app es y guarda', text: 'Toca la flecha › de la acción y, en «App», elige la misma app. Toca ‹ arriba a la izquierda para guardar.' },
      { title: 'Pruébalo', text: 'Vuelve a Yala, toca «Listo, a probar» y haz un pago pequeño. También puedes tocar «Probar con un aviso de ejemplo». El gasto llega a tu Bandeja para que lo guardes.' },
    ],
    notes: [
      'El texto del aviso no sale de tu iPhone: solo se guarda el gasto en tu Bandeja.',
      'Funciona también con tus datos en iCloud, sin cuenta de Yala.',
      'Con iOS 26, la app se elige en el mismo paso que «Notificación», y la guía de Yala tiene un paso menos.',
      'Las claves, promociones y avisos de saldo no dejan nada en tu Bandeja.',
    ],
    feature: '/funciones/bandeja/',
    source: 'aviso-del-banco',
    appSteps: [1, 2, 3, 4, 5, 6, 7, 8, 9],
  },
  {
    slug: 'conecta-tu-ia',
    title: 'Conecta tu IA',
    metaTitle: 'Guía: conectar Claude, ChatGPT o Grok a Yala, paso a paso',
    description: 'Cómo conectar a Yala el asistente que ya usas (Claude, ChatGPT o Grok) para preguntarle por tus gastos o pedirle que anote uno. Paso a paso y en PDF.',
    lede: 'Le preguntas por tus gastos o le dices «apunta 25 de almuerzo». Lo que apunte te espera en la Bandeja.',
    length: 'Unos minutos, una sola vez',
    plan: 'Gratis, con tu cuenta de Yala',
    steps: [
      { title: 'Elige qué IA usas', text: 'En Yala, ve a Ajustes, «Integraciones», elige Claude, ChatGPT o Grok, y toca «Empezar». Si ahí dice «Necesita tu cuenta», primero toca «Pasar mis datos a mi cuenta»: tu IA no puede leerlos en iCloud.' },
      { title: 'Copia la dirección de Yala para tu IA', text: 'Toca «Copiar dirección». Es la que le vas a dar a tu asistente.' },
      { title: 'Añádela en tu asistente', text: 'En Claude: «Ajustes», «Conectores», «Añadir conector personalizado». Ponle de nombre «Yala» y pega la dirección.' },
      { title: 'Conecta y acepta el permiso', text: 'Toca «Conectar», acepta el permiso de Yala e inicia sesión con Apple o Google, con la misma cuenta que usas en Yala.' },
      { title: 'Pídele que anote', text: 'Toca «Listo, a probar» y dile, por ejemplo, «Apunta un almuerzo de 25 en Yala». El gasto llega a tu Bandeja, en la pestaña «De tu IA», para que lo guardes.' },
    ],
    notes: [
      'En ChatGPT hace falta un plan de pago y activar su modo desarrollador («Ajustes», «Apps y conectores», «Ajustes avanzados»). Ahí creas un conector «Yala» con autenticación OAuth.',
      'En Grok, busca la opción para añadir un conector personalizado (MCP) y pega la misma dirección.',
      'Tu asistente lee tus cuentas, registros, presupuestos y pagos recurrentes. Nunca cambia ni borra nada, ni ve lo que llevas en Compartido.',
      'La desconectas cuando quieras en Ajustes, «Integraciones», en el detalle de tu asistente.',
    ],
    feature: '/funciones/tu-ia/',
    source: 'conecta-tu-ia',
    appSteps: [1, 2, 3, 4, 5],
  },
];

export const guideBySlug = (slug: string) => guides.find((g) => g.slug === slug);
