// Textos de la portada (rediseño de diciembre de 2026). Español e inglés.
//
// Viven aquí y no en `i18n/translations.ts` a propósito: ese archivo sigue siendo la fuente de los textos
// legales, de los precios y de los idiomas que hoy no tienen portada, y no se le borra nada.
//
// Reglas de estos textos (docs/web-renovacion-2026-12/direccion-de-diseno.md):
//  · Cada afirmación se puede señalar en la app. Los ejemplos salen de la captura que tienen al lado.
//  · Las palabras de la app: «Bandeja», «Compartido», «guardar», «registro».
//  · Sin rayas largas, sin «sin esfuerzo», sin promesas que la app no cumple.
import type { CopyLang } from './site';

/** Un camino a la Bandeja y el borrador de ejemplo que deja. */
export interface Origin {
  name: string;
  how: string;
  plan: string;
  title: string;
  meta: string;
  amount: string;
  /** Etiquetas de origen, como las pinta la Bandeja. */
  sources: string[];
  note: string;
}
export interface Stop { time: string; title: string; text: string; media: string; alt: string }
export interface Qa { q: string; a: string }
export interface BillLine { item: string; amount: number; who: number[] }

export interface HomeCopy {
  meta: { description: string };
  nav: { features: string; shared: string; ai: string; plans: string; help: string; download: string; menu: string };
  hero: {
    h1a: string; h1b: string; lede: string; cta: string; ctaNote: string; platform: string;
    videoAlt: string;
  };
  inbox: {
    h2: string; lede: string; originsLabel: string; origins: Origin[]; note: string; arrives: string;
  };
  shared: {
    h2: string; lede: string; free: string; modesLabel: string;
    person: { tab: string; text: string; alt: string };
    bill: {
      tab: string; text: string; alt: string; place: string; hint: string; payer: string; owes: string;
      people: string[]; lines: BillLine[]; currency: string; each: string;
    };
    group: { tab: string; text: string; alt: string; rows: { who: string; amount: string }[]; rowsNote: string };
    note: string; pause: string; play: string;
  };
  day: { h2: string; lede: string; stops: Stop[]; all: string };
  ai: {
    h2: string;
    yours: { name: string; plan: string; lede: string; chat: { u: string; a: string }[]; note: string; alt: string; caption: string };
    yala: { name: string; plan: string; lede: string; note: string; link: string; alt: string };
  };
  privacy: {
    h2: string;
    icloud: { title: string; text: string };
    cloud: { title: string; text: string };
    switch: string; alt: string;
    notTitle: string; nots: string[]; more: string; policy: string;
  };
  plans: {
    h2: string; free: string[]; proIntro: string; pro: string[]; trial: string; sharedFree: string;
  };
  faq: { h2: string; items: Qa[]; more: string };
  web: { tag: string; h2: string; text: string; note: string };
  close: { sign: string; name: string; role: string };
  footer: {
    product: string; share: string; help: string; legal: string;
    links: {
      log: string; inbox: string; budgets: string; yalaAi: string; plans: string;
      person: string; bill: string; groups: string; importSplit: string;
      faq: string; guides: string; contact: string; privacy: string; terms: string;
    };
    language: string; theme: string; themeDark: string; themeLight: string; made: string;
  };
  video: { pause: string; play: string };
}

const es: HomeCopy = {
  meta: { description: 'Yala es la app de finanzas personales para iPhone donde el gasto se anota casi solo: llega a tu Bandeja por Apple Pay o por el aviso de tu banco, tú lo guardas, y compartir gastos es gratis.' },
  nav: { features: 'Funciones', shared: 'Compartido', ai: 'Tu IA', plans: 'Planes', help: 'Ayuda', download: 'Descargar', menu: 'Menú' },
  hero: {
    h1a: 'Ya la',
    h1b: 'hiciste.',
    lede: 'Pagas, y el gasto ya está en Yala. Con Apple Pay, con el aviso de tu banco o con una captura, llega a tu Bandeja. Tú solo lo guardas.',
    cta: 'Descargar gratis',
    ctaNote: 'Gratis. Sin cuenta si usas tu iCloud. No se conecta a tu banco.',
    platform: 'Solo iPhone, iOS 26 o superior.',
    videoAlt: 'Video de la app: se abre la Bandeja de Entrada con los gastos que llegaron solos y se guardan de un toque.',
  },
  inbox: {
    h2: 'Todo llega a un solo lugar. Tú confirmas.',
    lede: 'La Bandeja junta lo que Yala apuntó por ti. Lo revisas, corriges lo que haga falta y lo guardas. Antes de eso, nada entra a tus cuentas.',
    originsLabel: 'Seis caminos, una Bandeja',
    origins: [
      { name: 'Apple Pay', how: 'Con un atajo, al pagar.', plan: 'Gratis',
        title: 'Starbucks', meta: 'Hoy', amount: 'S/ 27.30', sources: ['Apple Pay'],
        note: 'Activas un atajo una vez. Desde ahí, cada pago con Apple Pay deja su borrador en tu Bandeja.' },
      { name: 'Aviso del banco', how: 'Con un atajo, al llegar la notificación.', plan: 'Gratis',
        title: 'Wong', meta: 'Hoy', amount: 'S/ 86.40', sources: ['Aviso del banco'],
        note: 'Otro atajo toma la notificación de la app de tu banco cuando llega y deja el borrador en tu Bandeja.' },
      { name: 'Correo del banco', how: 'Reenvías el aviso a tu dirección de Yala.', plan: 'Gratis, con cuenta en la nube',
        title: 'Starbucks', meta: 'Hoy', amount: 'S/ 27.30', sources: ['Apple Pay', 'Correo'],
        note: 'Yala te da una dirección solo tuya. Si esa compra ya había llegado por Apple Pay, la ves una sola vez.' },
      { name: 'Tu IA', how: 'Claude, ChatGPT o Grok dejan el borrador.', plan: 'Gratis, con cuenta en la nube',
        title: 'Almuerzo equipo', meta: 'Hoy', amount: 'S/ 42.50', sources: ['Claude'],
        note: 'Se lo dices a tu asistente y el borrador aparece en tu Bandeja con su etiqueta.' },
      { name: 'Captura o foto', how: 'Desde el menú de compartir.', plan: 'Pro',
        title: 'Taxi aeropuerto', meta: 'Hoy', amount: 'S/ 18.40', sources: ['Captura'],
        note: 'Compartes la captura del comprobante o la foto del recibo y Yala la lee. Tienes 5 fotos de prueba en el plan gratis.' },
      { name: 'Voz', how: 'Lo dictas.', plan: 'Pro',
        title: 'Mercado', meta: 'Hoy', amount: 'S/ 50.00', sources: ['Voz'],
        note: 'Dices «gasté 50 soles en el mercado» y queda como borrador. Tienes 5 notas de voz de prueba en el plan gratis.' },
    ],
    note: 'Yala no se conecta a tu banco ni lee tu correo. Solo ve lo que tú le pasas.',
    arrives: 'Así llega a tu Bandeja',
  },
  shared: {
    h2: '¿Quién debe a quién? Yala lo sabe.',
    lede: 'El viaje, el depa, la cena. Anotas como siempre y Yala reparte, simplifica las deudas y te dice a quién pagarle.',
    free: 'Todo Compartido es gratis.',
    modesLabel: 'Tres maneras de compartir',
    person: {
      tab: 'Con una persona',
      text: 'La invitas con un enlace y llevan la cuenta entre los dos. No hace falta crear un grupo.',
      alt: 'Pantalla de Compartido con una persona: los gastos entre los dos y quién le debe a quién.',
    },
    bill: {
      tab: 'Una boleta',
      text: 'En la app es una foto. Yala lee la boleta y tú dices quién consumió qué. Sirve con quien sea, aunque no use Yala.',
      alt: 'Video de la app: se divide una boleta entre varias personas sin crear un grupo.',
      place: 'La Mar · viernes',
      hint: 'Prueba aquí: toca un nombre para quitarlo de una línea.',
      payer: 'pagó la boleta',
      owes: 'le debe a',
      people: ['Ana', 'Beto', 'Camila'],
      lines: [
        { item: '2 lomos saltados', amount: 76, who: [0, 1] },
        { item: '1 ceviche', amount: 42, who: [2] },
        { item: '3 chichas', amount: 24, who: [0, 1, 2] },
        { item: 'Propina', amount: 14, who: [0, 1, 2] },
      ],
      currency: 'S/',
      each: 'Su parte',
    },
    group: {
      tab: 'Un grupo',
      text: 'Para el viaje o la casa. Si ya tienes uno en Splitwise o Tricount, lo traes con sus gastos y sigues donde lo dejaste.',
      alt: 'Saldos de un grupo en Yala: quién debe a quién, ya simplificado.',
      rows: [
        { who: 'Beto le debe a Camila', amount: 'S/ 110.00' },
        { who: 'Ana le debe a Camila', amount: 'S/ 80.00' },
      ],
      rowsNote: 'Tres deudas cruzadas quedan en dos pagos. Yala hace esa cuenta.',
    },
    note: 'Saldas una parte o todo de una vez. Los importes solo los ven quienes comparten contigo.',
    pause: 'Pausar el cambio automático',
    play: 'Reanudar el cambio automático',
  },
  day: {
    h2: 'No cambias tu día. Yala lo sigue.',
    lede: 'Un martes cualquiera, y cómo queda anotado.',
    stops: [
      {
        time: '8:10', title: 'Café antes de entrar',
        text: 'Pagas con Apple Pay. Cuando guardas el teléfono, el gasto ya te espera en la Bandeja.',
        media: 'dia-cafe', alt: 'Fila de la Bandeja con un pago que llegó por Apple Pay.',
      },
      {
        time: '13:30', title: 'Almuerzo con Ana y Beto',
        text: 'Una foto de la boleta y cada uno sabe cuánto pone. Sin crear un grupo.',
        media: 'dia-almuerzo', alt: 'Boleta dividida entre tres personas en Yala.',
      },
      {
        time: '16:45', title: 'Taxi en efectivo',
        text: 'Lo escribes tú: «taxi 18 @efectivo». Dos toques, o un atajo de Siri si vas con las manos ocupadas.',
        media: 'dia-taxi', alt: 'Nuevo registro en Yala escrito con un atajo de cuenta.',
      },
      {
        time: '19:05', title: 'Compras de la semana',
        text: 'Llega el aviso de tu banco. Si ese presupuesto se está pasando, Yala te lo dice antes de fin de mes.',
        media: 'dia-compras', alt: 'Presupuestos en Yala con su avance y una alerta.',
      },
      {
        time: 'Fin de mes', title: 'Un número',
        text: 'Tu salud financiera sobre 100 y qué conviene mirar. Y si solo te importa lo que gastas, activas «Solo gastos» y Yala esconde saldos e ingresos.',
        media: 'dia-mes', alt: 'Tu salud financiera en Yala: una nota sobre 100 y lo que conviene mirar.',
      },
    ],
    all: 'Ver todas las funciones',
  },
  ai: {
    h2: 'Usa la IA que ya tienes. O la de Yala.',
    yours: {
      name: 'Tu IA', plan: 'Gratis',
      lede: 'Conecta Claude, ChatGPT o Grok a Yala. Le preguntas por tus números o le pides que anote un gasto, sin abrir la app.',
      chat: [
        { u: 'Anota 42.50 del almuerzo con el equipo', a: 'Listo. Dejé el borrador en tu Bandeja de Yala: S/ 42.50, «Almuerzo equipo». Guárdalo en la app.' },
      ],
      note: 'Lee tus datos y deja borradores en tu Bandeja. No cambia ni borra nada. Necesita tu cuenta en la nube y la desconectas cuando quieras.',
      alt: 'La pestaña «De tu IA» de la Bandeja, con borradores que dejaron Claude y ChatGPT.',
      caption: 'Así llegan a la app: cada borrador dice qué asistente lo dejó.',
    },
    yala: {
      name: 'Yala IA', plan: 'Pro',
      lede: 'El asistente dentro de la app. Conoce tus números y responde en lenguaje normal. Si se lo pides, anota por ti.',
      note: 'Solo funciona si tú la activas, y antes te decimos qué comparte.',
      link: 'Más en Privacidad',
      alt: 'Conversación con Yala IA dentro de la app.',
    },
  },
  privacy: {
    h2: 'Tú eliges dónde viven tus datos.',
    icloud: {
      title: 'En tu iCloud privado',
      text: 'Viven en tu iPhone y se sincronizan por tu iCloud. No creas una cuenta de Yala y nosotros no podemos leerlos.',
    },
    cloud: {
      title: 'En tu cuenta en la nube',
      text: 'Entras con Apple o con Google y se guardan en los servidores de Yala, para usarlos desde cualquier dispositivo. El correo del banco y Tu IA funcionan con ella.',
    },
    switch: 'Puedes pasar de uno a otro cuando quieras.',
    alt: 'Pantalla de Yala donde eliges entre tu iCloud privado y tu cuenta en la nube.',
    notTitle: 'Lo que no hacemos',
    nots: [
      'Conectarnos a tu banco. Nunca te pedimos tus claves.',
      'Leer tu correo. Solo llegan los avisos que tú reenvías.',
      'Vender tus datos ni poner publicidad.',
      'Rastrearte entre apps y webs de otras empresas.',
    ],
    more: 'Qué sale de tu teléfono con cada función está en la',
    policy: 'Política de Privacidad',
  },
  plans: {
    h2: 'Empieza gratis. Pasa a Pro si lo necesitas.',
    free: [
      'Anotar a mano, con atajos de Siri y widgets',
      '4 cuentas y 3 presupuestos con alertas',
      'Compartido completo: personas, boletas y grupos',
      'Apple Pay, correo del banco y Tu IA en tu Bandeja',
      'Importar y exportar en CSV o Excel',
      'Más de 50 divisas',
      '5 notas de voz y 5 fotos para probar',
    ],
    proIntro: 'Todo lo de Gratis, más:',
    pro: [
      'Dictar tus gastos',
      'Leer recibos, capturas y PDF',
      'Yala IA, tu asistente',
      'Resúmenes de tu mes con IA',
      'Cuentas sin límite',
      'Presupuestos sin límite',
      'Temas Pro',
      'Íconos premium',
    ],
    trial: '1 mes de prueba gratis. Si dejas Pro, conservas todos tus datos: solo se apagan las funciones Pro.',
    sharedFree: 'Compartir no cuesta en ningún plan.',
  },
  faq: {
    h2: 'Antes de descargar',
    items: [
      { q: '¿Yala entra a mi banco o a mi correo?', a: 'No. Yala no se conecta a tu banco ni te pide claves. De tu correo solo ve los avisos que tú reenvías a la dirección que te da la app.' },
      { q: '¿Compartir gastos cuesta?', a: 'No. Compartido es gratis completo: con una persona, con una boleta o con un grupo. Leer boletas con foto tiene un tope diario, más alto en Pro.' },
      { q: '¿Puedo usar mi propia IA?', a: 'Sí. Conectas Claude, ChatGPT o Grok desde Ajustes y le pides que anote o que te diga cómo vas. En Yala es gratis y pide tu cuenta en la nube.' },
      { q: '¿Y mis pagos por Yape, Plin o tarjeta?', a: 'Con Apple Pay llegan solos a tu Bandeja cuando activas el atajo. Si tu banco te avisa de cada pago, reenvías ese correo a Yala. Lo demás lo anotas en dos toques, o con Pro compartes la captura del comprobante.' },
      { q: '¿Qué pasa si cambio de teléfono?', a: 'Con tu iCloud privado, configura el nuevo iPhone con la misma cuenta de iCloud y todo estará ahí. Con tu cuenta en la nube, inicia sesión con la misma cuenta de Apple o Google y tus datos vuelven.' },
      { q: '¿Y si dejo de pagar Pro?', a: 'No pierdes nada: tus datos se quedan y solo se apagan las funciones Pro.' },
    ],
    more: 'Más respuestas en Ayuda',
  },
  web: {
    tag: 'Próximamente',
    h2: 'Tu Panel, en la pantalla grande.',
    text: 'Vas a poder mirar tu mes y anotar desde la computadora. Lo que anotes ahí llegará a tu Bandeja.',
    note: 'Funcionará con tu cuenta en la nube.',
  },
  close: {
    sign: '«Yala» viene de «ya la hice». La hice para mí, en Lima, y resultó que más gente la quería.',
    name: 'Jürgen',
    role: 'hace Yala',
  },
  footer: {
    product: 'Producto', share: 'Compartir', help: 'Ayuda', legal: 'Legal',
    links: {
      log: 'Anotar gastos', inbox: 'Bandeja y correo del banco', budgets: 'Presupuestos', yalaAi: 'Yala IA', plans: 'Planes',
      person: 'Con una persona', bill: 'Dividir una boleta', groups: 'Grupos', importSplit: 'Traer de Splitwise',
      faq: 'Dudas frecuentes', guides: 'Guías', contact: 'Contacto', privacy: 'Privacidad', terms: 'Términos',
    },
    language: 'Idioma', theme: 'Tema', themeDark: 'Oscuro', themeLight: 'Claro', made: 'Hecho en Lima',
  },
  video: { pause: 'Pausar el video', play: 'Reproducir el video' },
};

const en: HomeCopy = {
  meta: { description: 'Yala is the personal finance app for iPhone where expenses almost log themselves: they land in your Inbox through Apple Pay or your bank alert, you save them, and sharing expenses is free.' },
  nav: { features: 'Features', shared: 'Shared', ai: 'Your AI', plans: 'Plans', help: 'Help', download: 'Download', menu: 'Menu' },
  hero: {
    h1a: 'Done.',
    h1b: 'Just like that.',
    lede: 'You pay, and the expense is already in Yala. Through Apple Pay, your bank alert or a screenshot, it lands in your Inbox. You just save it.',
    cta: 'Download free',
    ctaNote: 'Free. No account if you use your iCloud. Never connects to your bank.',
    platform: 'iPhone only, iOS 26 or later.',
    videoAlt: 'Video of the app: the Inbox opens with expenses that arrived on their own and they are saved in one tap.',
  },
  inbox: {
    h2: 'Everything lands in one place. You confirm.',
    lede: 'The Inbox gathers what Yala noted for you. You review it, fix what needs fixing and save it. Until then, nothing touches your accounts.',
    originsLabel: 'Six ways in, one Inbox',
    origins: [
      { name: 'Apple Pay', how: 'With a shortcut, when you pay.', plan: 'Free',
        title: 'Starbucks', meta: 'Today', amount: '$27.30', sources: ['Apple Pay'],
        note: 'You turn on a shortcut once. From then on, every Apple Pay payment leaves a draft in your Inbox.' },
      { name: 'Bank notification', how: 'With a shortcut, when it arrives.', plan: 'Free',
        title: 'Whole Foods', meta: 'Today', amount: '$86.40', sources: ['Bank notification'],
        note: 'Another shortcut picks up your bank app’s notification when it arrives and leaves the draft in your Inbox.' },
      { name: 'Bank email', how: 'You forward the alert to your Yala address.', plan: 'Free, with a cloud account',
        title: 'Starbucks', meta: 'Today', amount: '$27.30', sources: ['Apple Pay', 'Email'],
        note: 'Yala gives you an address of your own. If that purchase already came in through Apple Pay, you see it once.' },
      { name: 'Your AI', how: 'Claude, ChatGPT or Grok leave the draft.', plan: 'Free, with a cloud account',
        title: 'Team lunch', meta: 'Today', amount: '$42.50', sources: ['Claude'],
        note: 'You tell your assistant and the draft shows up in your Inbox with its label.' },
      { name: 'Screenshot or photo', how: 'From the share menu.', plan: 'Pro',
        title: 'Airport taxi', meta: 'Today', amount: '$18.40', sources: ['Screenshot'],
        note: 'You share the receipt screenshot or a photo and Yala reads it. The free plan includes 5 photos to try.' },
      { name: 'Voice', how: 'You say it.', plan: 'Pro',
        title: 'Groceries', meta: 'Today', amount: '$50.00', sources: ['Voice'],
        note: 'You say “I spent 50 on groceries” and it becomes a draft. The free plan includes 5 voice notes to try.' },
    ],
    note: 'Yala never connects to your bank or reads your mail. It only sees what you hand it.',
    arrives: 'This is how it lands in your Inbox',
  },
  shared: {
    h2: 'Who owes whom? Yala knows.',
    lede: 'The trip, the flat, the dinner. You log as usual and Yala splits it, simplifies the debts and tells you who to pay.',
    free: 'Everything in Shared is free.',
    modesLabel: 'Three ways to share',
    person: {
      tab: 'With one person',
      text: 'You invite them with a link and keep the tab between the two of you. No group needed.',
      alt: 'Shared with one person in Yala: the expenses between you two and who owes whom.',
    },
    bill: {
      tab: 'One bill',
      text: 'In the app it is a photo. Yala reads the bill and you say who had what. It works with anyone, even if they do not use Yala.',
      alt: 'Video of the app: a bill is split among several people without creating a group.',
      place: 'La Mar · Friday',
      hint: 'Try it here: tap a name to remove it from a line.',
      payer: 'paid the bill',
      owes: 'owes',
      people: ['Ana', 'Ben', 'Camila'],
      lines: [
        { item: '2 lomo saltado', amount: 76, who: [0, 1] },
        { item: '1 ceviche', amount: 42, who: [2] },
        { item: '3 drinks', amount: 24, who: [0, 1, 2] },
        { item: 'Tip', amount: 14, who: [0, 1, 2] },
      ],
      currency: '$',
      each: 'Their share',
    },
    group: {
      tab: 'A group',
      text: 'For the trip or the house. If you already have one in Splitwise or Tricount, you bring it over with its expenses and pick up where you left off.',
      alt: 'Group balances in Yala: who owes whom, already simplified.',
      rows: [
        { who: 'Ben owes Camila', amount: '$110.00' },
        { who: 'Ana owes Camila', amount: '$80.00' },
      ],
      rowsNote: 'Three crossed debts become two payments. Yala does that math.',
    },
    note: 'You settle part or all at once. Amounts are only visible to the people you share with.',
    pause: 'Pause automatic switching',
    play: 'Resume automatic switching',
  },
  day: {
    h2: 'Your day stays the same. Yala keeps up.',
    lede: 'An ordinary Tuesday, and how it ends up logged.',
    stops: [
      {
        time: '8:10', title: 'Coffee on the way in',
        text: 'You pay with Apple Pay. By the time your phone is back in your pocket, the expense is waiting in your Inbox.',
        media: 'dia-cafe', alt: 'Inbox row with a payment that arrived through Apple Pay.',
      },
      {
        time: '1:30', title: 'Lunch with Ana and Ben',
        text: 'One photo of the bill and everyone knows their share. No group needed.',
        media: 'dia-almuerzo', alt: 'A bill split among three people in Yala.',
      },
      {
        time: '4:45', title: 'Taxi, paid in cash',
        text: 'You type it yourself: “taxi 18 @cash”. Two taps, or a Siri shortcut when your hands are full.',
        media: 'dia-taxi', alt: 'New record in Yala typed with an account shortcut.',
      },
      {
        time: '7:05', title: 'Groceries for the week',
        text: 'Your bank alert arrives. If that budget is running over, Yala tells you before the month ends.',
        media: 'dia-compras', alt: 'Budgets in Yala with their progress and an alert.',
      },
      {
        time: 'Month end', title: 'One number',
        text: 'Your financial health out of 100 and what deserves a look. And if you only care about what you spend, turn on “Expenses only” and Yala hides balances and income.',
        media: 'dia-mes', alt: 'Your financial health in Yala: a score out of 100 and what deserves a look.',
      },
    ],
    all: 'See all features',
  },
  ai: {
    h2: 'Use the AI you already have. Or Yala’s.',
    yours: {
      name: 'Your AI', plan: 'Free',
      lede: 'Connect Claude, ChatGPT or Grok to Yala. Ask about your numbers or have it log an expense, without opening the app.',
      chat: [
        { u: 'Log 42.50 for lunch with the team', a: 'Done. I left the draft in your Yala Inbox: $42.50, “Team lunch”. Save it in the app.' },
      ],
      note: 'It reads your data and leaves drafts in your Inbox. It never changes or deletes anything. It needs your cloud account and you can disconnect it anytime.',
      alt: 'The “From your AI” tab of the Inbox, with drafts left by Claude and ChatGPT.',
      caption: 'This is how they arrive in the app: each draft says which assistant left it.',
    },
    yala: {
      name: 'Yala AI', plan: 'Pro',
      lede: 'The assistant inside the app. It knows your numbers and answers in plain language. Ask, and it logs for you.',
      note: 'It only works if you turn it on, and we tell you what it shares first.',
      link: 'More in Privacy',
      alt: 'A conversation with Yala AI inside the app.',
    },
  },
  privacy: {
    h2: 'You choose where your data lives.',
    icloud: {
      title: 'In your private iCloud',
      text: 'It lives on your iPhone and syncs through your iCloud. You create no Yala account and we cannot read it.',
    },
    cloud: {
      title: 'In your cloud account',
      text: 'You sign in with Apple or Google and it is stored on Yala’s servers, so you can use it from any device. Bank email and Your AI run on it.',
    },
    switch: 'You can move from one to the other whenever you want.',
    alt: 'Yala screen where you choose between your private iCloud and your cloud account.',
    notTitle: 'What we do not do',
    nots: [
      'Connect to your bank. We never ask for your credentials.',
      'Read your mail. Only the alerts you forward arrive.',
      'Sell your data or show ads.',
      'Track you across other companies’ apps and websites.',
    ],
    more: 'What leaves your phone with each feature is in the',
    policy: 'Privacy Policy',
  },
  plans: {
    h2: 'Start free. Go Pro if you need it.',
    free: [
      'Logging by hand, with Siri shortcuts and widgets',
      '4 accounts and 3 budgets with alerts',
      'All of Shared: people, bills and groups',
      'Apple Pay, bank email and Your AI in your Inbox',
      'CSV and Excel import and export',
      'More than 50 currencies',
      '5 voice notes and 5 photos to try',
    ],
    proIntro: 'Everything in Free, plus:',
    pro: [
      'Dictate your expenses',
      'Read receipts, screenshots and PDFs',
      'Yala AI, your assistant',
      'AI summaries of your month',
      'Unlimited accounts',
      'Unlimited budgets',
      'Pro themes',
      'Premium icons',
    ],
    trial: '1 month free trial. If you leave Pro you keep all your data: only the Pro features turn off.',
    sharedFree: 'Sharing costs nothing on either plan.',
  },
  faq: {
    h2: 'Before you download',
    items: [
      { q: 'Does Yala get into my bank or my email?', a: 'No. Yala never connects to your bank or asks for credentials. From your email it only sees the alerts you forward to the address the app gives you.' },
      { q: 'Does sharing expenses cost anything?', a: 'No. Shared is entirely free: with one person, with a bill or with a group. Reading bills from a photo has a daily cap, higher on Pro.' },
      { q: 'Can I use my own AI?', a: 'Yes. You connect Claude, ChatGPT or Grok from Settings and ask it to log or to tell you how you are doing. In Yala it is free and needs your cloud account.' },
      { q: 'What about card and wallet payments?', a: 'With Apple Pay they reach your Inbox on their own once the shortcut is on. If your bank emails you about each payment, you forward that email to Yala. Anything else takes two taps, or with Pro you share a screenshot of the receipt.' },
      { q: 'What happens if I switch phones?', a: 'With your private iCloud, set up the new iPhone with the same iCloud account and everything will be there. With your cloud account, sign in with the same Apple or Google account and your data comes back.' },
      { q: 'What if I stop paying for Pro?', a: 'You lose nothing: your data stays and only the Pro features turn off.' },
    ],
    more: 'More answers in Help',
  },
  web: {
    tag: 'Coming soon',
    h2: 'Your dashboard, on the big screen.',
    text: 'You will be able to review your month and log from your computer. What you log there will land in your Inbox.',
    note: 'It will work with your cloud account.',
  },
  close: {
    sign: '“Yala” comes from “ya la hice”, Spanish for “already done”. I made it for myself, in Lima, and it turned out more people wanted it.',
    name: 'Jürgen',
    role: 'makes Yala',
  },
  footer: {
    product: 'Product', share: 'Sharing', help: 'Help', legal: 'Legal',
    links: {
      log: 'Expense tracker', inbox: 'Inbox and bank email', budgets: 'Budgets', yalaAi: 'Yala AI', plans: 'Plans',
      person: 'With one person', bill: 'Split a bill', groups: 'Groups', importSplit: 'Bring from Splitwise',
      faq: 'FAQ', guides: 'Guides', contact: 'Contact', privacy: 'Privacy', terms: 'Terms',
    },
    language: 'Language', theme: 'Theme', themeDark: 'Dark', themeLight: 'Light', made: 'Made in Lima',
  },
  video: { pause: 'Pause the video', play: 'Play the video' },
};

const home: Record<CopyLang, HomeCopy> = { es, en };

export const getHome = (lang: CopyLang): HomeCopy => home[lang];
