// Guías paso a paso (rediseño de diciembre de 2026): las funciones con más pasos, en video corto y en PDF.
// Qué guías hay, en qué orden y por qué: docs/web-renovacion-2026-12/tutoriales.md.
// Solo en español por ahora: el video y las capturas del PDF se graban por idioma.
// Los pasos usan los nombres de los botones tal como los escribe la app (2.3.1).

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
   *  página. No se numeran igual (en la app hay un paso por pantalla). Sin guía en la app, se omite: el QR lleva a esta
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
      { title: 'Mira cuánto le toca a cada uno', text: 'Yala muestra la parte de cada persona y cuánto te deben. Arriba puedes cambiar quién pagó.' },
      { title: 'Comparte la imagen del reparto', text: 'Elige el diseño y si va solo el resumen o con detalle, y mándala por donde quieras.' },
      { title: 'Registra tu parte', text: 'Queda como un gasto tuyo, o la mandas a la Bandeja para revisarla después. Lo de los demás no entra en tus registros.' },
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
      { title: 'Completa lo que falta', text: 'Si al borrador le falta la categoría, la eliges. Yala propone una por el comercio.' },
      { title: 'Guarda', text: 'El gasto pasa a tus registros. Si prefieres decidir más tarde, toca «Dejar para después».' },
      { title: 'Guarda los listos de una vez', text: 'De vuelta en la Bandeja, «Guardar los listos» guarda todos los que tienen todo. Los que les falta algo se quedan esperando.' },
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
      { title: 'Abre «Correos»', text: 'En la app, ve a Ajustes, «Integraciones», y toca «Correos».' },
      { title: 'Copia tu dirección de Yala', text: 'Es solo tuya. Toca «Copiar dirección»: queda guardada para pegarla en tu correo.' },
      { title: 'Elige tu correo', text: 'Gmail, Outlook o iCloud Mail. La app abre una guía con cada paso y recuerda por dónde ibas.' },
      { title: 'Agrega y confirma la dirección', text: 'Se hace en la web del correo, desde una computadora o desde Safari. En Gmail, la agregas en Reenvío; Gmail manda un código y Yala te lo muestra para que lo pegues.' },
      { title: 'Crea el filtro o la regla', text: 'Con la dirección de tu banco en «De» y la acción de reenviar a tu dirección de Yala. En Outlook y en iCloud Mail es una regla.' },
      { title: 'Espera el próximo aviso', text: 'No hay que hacer nada más. Cuando tu banco te escriba, el borrador aparece en tu Bandeja para que lo guardes.' },
    ],
    notes: [
      'Antes de empezar, busca la dirección de tu banco: abre un aviso que te haya mandado y mira quién lo envía, en «De».',
      'En Gmail no elijas «Reenviar una copia del correo entrante»: eso mandaría todo tu correo. Solo el filtro de tu banco.',
      'Yala lee cada aviso para sacar el registro y no guarda el correo.',
      'Si pasa un día y no llega nada, revisa que el filtro use la misma dirección que aparece en «De».',
    ],
    feature: '/funciones/correo-del-banco/',
    source: 'correo-banco',
    appSteps: [1, 3, 2, 5, 7, 8],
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
      { title: 'Abre Atajos', text: 'Abre la app Atajos y entra en «Automatización». Si no la ves abajo, está en Biblioteca.' },
      { title: 'Crea la automatización', text: 'Toca +, elige «Cartera» y marca las tarjetas que usas. Si te lo ofrece, elige «Ejecutar de inmediato».' },
      { title: 'Selecciona el atajo de Yala', text: 'Si te lo pide, toca «Crear nuevo atajo». Busca Yala y elige «Registrar pago de Apple Pay».' },
      { title: 'Configura los parámetros', text: 'En Cantidad selecciona «Entrada de atajo» y luego «Cantidad». En Comercio, «Entrada de atajo» y luego «Comercio». Si aparece «Mostrar al ejecutar», desactívalo.' },
      { title: 'Conecta la tarjeta (opcional)', text: 'En la acción de Yala, toca «Mostrar más» y en «Tarjeta» elige la variable Tarjeta. Así Yala sabe con qué cuenta pagaste.' },
      { title: 'Paga con Apple Pay', text: 'El borrador aparece en tu Bandeja con el importe y el comercio. Lo revisas y lo guardas.' },
    ],
    notes: [
      'La app te lleva por estos mismos pasos en Ajustes, Tutoriales, «Registrar con Apple Pay», y guarda tu avance.',
      'Si el mismo pago llega también por el correo del banco, lo ves una sola vez.',
    ],
    feature: '/funciones/bandeja/',
    source: 'apple-pay',
    appSteps: [1, 2, 3, 4, 6, 7],
  },
  {
    slug: 'avisos-de-apps',
    title: 'Avisos de apps: de la notificación a tu Bandeja',
    metaTitle: 'Guía: que las notificaciones de tu banco se anoten solas en Yala',
    description: 'Cómo hacer que la notificación que te manda tu banco con cada compra deje un borrador en la Bandeja de Yala, con una automatización de la app Atajos. Paso a paso y en PDF.',
    lede: 'Tu banco te avisa de cada compra con una notificación. Una automatización de Atajos se la pasa a Yala y el gasto te espera en la Bandeja.',
    length: 'Unos minutos, una sola vez',
    plan: 'Gratis',
    steps: [
      { title: 'Elige tu banco en Yala', text: 'En la app, ve a Ajustes, «Integraciones», «Avisos de apps», y elige tu banco. Yala te muestra los pasos para tu versión de iOS.' },
      { title: 'Crea una automatización en Atajos', text: 'Abre la app Atajos, que viene con tu iPhone, entra en «Automatización» y crea una nueva.' },
      { title: 'Elige «Notificación» y la app de tu banco', text: 'Toca «Notificación», luego «App» y elige la app de tu banco, sin ningún filtro. Marca «Ejecutar inmediatamente».' },
      { title: 'Añade la acción de Yala', text: 'Busca «Yala» y elige «Registrar movimiento desde texto».' },
      { title: 'Dile qué leer', text: 'En «Texto», elige la variable «Notificación». En «Banco», elige tu banco. Guarda.' },
      { title: 'Vuelve a Yala y confírmalo', text: 'Toca «Ya lo configuré». Haz una compra pequeña con tu tarjeta: la verás en «Avisos de apps» y en tu Bandeja.' },
    ],
    notes: [
      'El texto del aviso no sale de tu iPhone: solo se guarda el gasto en tu Bandeja.',
      'Funciona también con tus datos en iCloud, sin cuenta de Yala.',
      'Las notificaciones de tu banco tienen que mostrar su contenido: en los Ajustes del iPhone, Notificaciones, la app de tu banco, «Previsualización: Siempre».',
      'Las claves, promociones y avisos de saldo no dejan nada en tu Bandeja.',
    ],
    feature: '/funciones/bandeja/',
    source: 'aviso-del-banco',
    appSteps: [1, 3, 4, 6, 7, 9],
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
      { title: 'Abre «Tu IA» en Yala', text: 'Está en Ajustes. Si tus datos viven en tu iCloud, primero los pasas a tu cuenta en Ajustes, «Dónde viven tus datos»: tu IA no puede leerlos en iCloud.' },
      { title: 'Copia la dirección del conector', text: 'Toca «Copiar». Es la dirección que le vas a dar a tu asistente.' },
      { title: 'Añade el conector en tu asistente', text: 'En Claude: Ajustes, Conectores, «Añadir conector personalizado». Ponle de nombre «Yala» y pega la dirección.' },
      { title: 'Conecta e inicia sesión', text: 'Toca Conectar, acepta el permiso de Yala e inicia sesión con Apple o Google, con la misma cuenta que usas en la app.' },
      { title: 'Pídele que anote', text: 'Por ejemplo, «apunta 25 de almuerzo». El borrador aparece en tu Bandeja, en la pestaña «De tu IA», para que lo guardes.' },
    ],
    notes: [
      'En ChatGPT hace falta un plan de pago y activar su modo desarrollador (Ajustes, Apps y conectores, Ajustes avanzados). Ahí creas un conector «Yala» con autenticación OAuth.',
      'En Grok, busca la opción para añadir un conector personalizado (MCP) y pega la misma dirección.',
      'Tu asistente lee tus cuentas, registros, presupuestos y pagos recurrentes. Nunca cambia ni borra nada, ni ve lo que llevas en Compartido.',
      'La desconectas cuando quieras desde la misma pantalla.',
    ],
    feature: '/funciones/tu-ia/',
    source: 'conecta-tu-ia',
    appSteps: [1, 2, 3, 4, 5],
  },
];

export const guideBySlug = (slug: string) => guides.find((g) => g.slug === slug);
