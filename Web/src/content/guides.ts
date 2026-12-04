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
      { title: 'Abre «Dividir una boleta»', text: 'Está en la pestaña Compartido.' },
      { title: 'Toma una foto de la boleta', text: 'También puedes elegirla de tus fotos o de tus archivos.' },
      { title: 'Di entre quiénes', text: 'Tú ya estás. Suma a los demás escribiendo su nombre, tengan Yala o no.' },
      { title: 'Elige cómo dividir', text: '«Por igual» reparte todo entre todos. «Personalizado» te deja decidir gasto por gasto. Toca «Repartir».' },
      { title: 'Revisa el reparto', text: 'Yala muestra lo que leyó. Toca quién paga cada gasto para cambiarlo.' },
      { title: 'Mira cuánto le toca a cada uno', text: 'Comparte la imagen del reparto por donde quieras y registra tu parte.' },
    ],
    notes: [
      'Si la boleta no se lee bien, escribes el total y se reparte por igual.',
      'También puedes escribir cómo dividirlo, por ejemplo «Carla paga lo suyo y el resto entre todos», y Yala lo arma.',
      'En el plan gratis lees hasta 5 boletas con foto al día.',
    ],
    feature: '/funciones/dividir-una-boleta/',
  },
  {
    slug: 'correo-del-banco',
    title: 'Correo del banco por reenvío',
    metaTitle: 'Guía: reenviar los avisos de tu banco a Yala, paso a paso',
    description: 'Cómo hacer que los avisos de consumo de tu banco lleguen solos a tu Bandeja de Yala: tu dirección de Yala y un filtro en Gmail, Outlook o iCloud Mail. En video y en PDF.',
    lede: 'Se hace una sola vez y toma unos minutos. Después, cada aviso de tu banco llega a tu Bandeja como borrador.',
    length: 'Unos minutos, una sola vez',
    plan: 'Gratis, con tu cuenta en la nube',
    steps: [
      { title: 'Busca la dirección de tu banco', text: 'Abre un aviso que te haya mandado y mira quién lo envía, en «De». Por ejemplo, notificaciones@tubanco.com.' },
      { title: 'Copia tu dirección de Yala', text: 'En la app, ve a Ajustes, «Correo del banco», y toca «Copiar dirección».' },
      { title: 'Abre tu correo en la web', text: 'En Gmail, Outlook o iCloud Mail, desde una computadora o desde Safari. La app de tu correo no tiene esta opción.' },
      { title: 'En Gmail, agrega y confirma la dirección', text: 'En Reenvío, agrega tu dirección de Yala. Gmail manda un código: Yala lo recibe y te lo muestra en «Correo del banco» para que lo pegues.' },
      { title: 'Crea el filtro o la regla', text: 'Con la dirección de tu banco en «De», y la acción de reenviar a tu dirección de Yala. En Outlook y en iCloud Mail es una regla.' },
      { title: 'Espera el próximo aviso', text: 'No hay que hacer nada más. Cuando tu banco te escriba, el borrador aparece en tu Bandeja para que lo guardes.' },
    ],
    notes: [
      'En Gmail no elijas «Reenviar una copia del correo entrante»: eso mandaría todo tu correo. Solo el filtro de tu banco.',
      'Yala lee cada aviso para sacar el registro y no guarda el correo.',
      'Si pasa un día y no llega nada, revisa que el filtro use la misma dirección que aparece en «De».',
    ],
    feature: '/funciones/correo-del-banco/',
  },
];

export const guideBySlug = (slug: string) => guides.find((g) => g.slug === slug);
