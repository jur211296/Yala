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
  /** A dónde lleva «Enséñame cómo»: la guía paso a paso o, si no hay, la página de la función. */
  guide: string;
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
    h2: string; lede: string; originsLabel: string; origins: Origin[]; note: string; arrives: string; showMe: string;
  };
  shared: {
    h2: string; lede: string; free: string; modesLabel: string;
    person: { tab: string; text: string; alt: string };
    bill: {
      tab: string; text: string; alt: string; place: string; hint: string; you: string; owes: string; owed: string;
      people: string[]; lines: BillLine[]; currency: string;
    };
    group: { tab: string; text: string; alt: string; name: string; rows: { who: string; amount: string }[]; rowsNote: string };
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
        note: 'Activas un atajo una vez. Desde ahí, cada pago con Apple Pay deja su borrador en tu Bandeja.',
        guide: '/guias/apple-pay/' },
      { name: 'Aviso del banco', how: 'Con un atajo, al llegar la notificación.', plan: 'Gratis',
        title: 'Wong', meta: 'Hoy', amount: 'S/ 86.40', sources: ['Aviso del banco'],
        note: 'Otro atajo le pasa a Yala la notificación de tu banco cuando llega. El texto del aviso no sale de tu iPhone: solo se guarda el gasto en tu Bandeja.',
        guide: '/guias/aviso-del-banco/' },
      { name: 'Correo del banco', how: 'Reenvías el aviso a tu dirección de Yala.', plan: 'Gratis, con cuenta en la nube',
        title: 'Starbucks', meta: 'Hoy', amount: 'S/ 27.30', sources: ['Apple Pay', 'Correo'],
        note: 'Yala te da una dirección solo tuya. Si esa compra ya había llegado por Apple Pay, la ves una sola vez.',
        guide: '/guias/correo-del-banco/' },
      { name: 'Tu IA', how: 'Claude, ChatGPT o Grok dejan el borrador.', plan: 'Gratis, con cuenta en la nube',
        title: 'Almuerzo equipo', meta: 'Hoy', amount: 'S/ 42.50', sources: ['Claude'],
        note: 'Se lo dices a tu asistente y el borrador aparece en tu Bandeja con su etiqueta.',
        guide: '/guias/conecta-tu-ia/' },
      { name: 'Captura o foto', how: 'Desde el menú de compartir.', plan: 'Pro',
        title: 'Yape a Rosa', meta: 'Hoy · de una captura', amount: 'S/ 35.00', sources: [],
        note: 'Compartes la captura del comprobante o la foto del recibo y Yala la lee. Tienes 5 fotos de prueba en el plan gratis.',
        guide: '/funciones/leer-comprobantes-de-pago/' },
      { name: 'Voz', how: 'Lo dictas.', plan: 'Pro',
        title: 'Mercado', meta: 'Hoy · dictado', amount: 'S/ 50.00', sources: [],
        note: 'Dices «gasté 50 soles en el mercado» y queda como borrador. Tienes 5 notas de voz de prueba en el plan gratis.',
        guide: '/funciones/anotar-gastos-por-voz-y-foto/' },
    ],
    note: 'Yala no se conecta a tu banco ni lee tu correo. Solo ve lo que tú le pasas.',
    arrives: 'Así llega a tu Bandeja',
    showMe: 'Enséñame cómo',
  },
  shared: {
    h2: '¿Quién debe a quién? Yala lo sabe.',
    lede: 'El viaje, el depa, la cena. Anotas como siempre y Yala reparte, simplifica las deudas y te dice a quién pagarle.',
    free: 'Todo Compartido es gratis.',
    modesLabel: 'Tres maneras de compartir',
    person: {
      tab: 'Una persona',
      text: 'La invitas con un enlace y llevan la cuenta entre los dos. No hace falta crear un grupo.',
      alt: 'Pantalla de Compartido con una persona: los gastos entre los dos y quién le debe a quién.',
    },
    bill: {
      tab: 'Una boleta',
      text: 'En la app es una foto. Yala lee la boleta y tú dices quién consumió qué. Sirve con quien sea, aunque no use Yala.',
      alt: 'Video de la app: se divide una boleta entre varias personas sin crear un grupo.',
      place: 'Cevichería El Muelle',
      hint: 'Es la boleta del video. Pruébala aquí: toca un nombre para quitarlo de un gasto.',
      you: 'Tu parte (pagaste tú)',
      owes: 'te debe',
      owed: 'Te deben',
      people: ['Tú', 'Carla', 'Martín', 'Rocío'],
      lines: [
        { item: 'Ceviche clásico', amount: 42, who: [0] },
        { item: 'Lomo saltado', amount: 48, who: [2] },
        { item: 'Ají de gallina', amount: 36, who: [1] },
        { item: 'Arroz con mariscos', amount: 45, who: [3] },
        { item: 'Chicha morada 1 L', amount: 24, who: [0, 1, 2, 3] },
        { item: 'Gaseosa 500 ml ×2', amount: 14, who: [1, 2] },
        { item: 'Leche de tigre para compartir', amount: 28, who: [0, 3] },
      ],
      currency: 'S/',
    },
    group: {
      tab: 'Un grupo',
      text: 'Para el viaje o la casa. Si ya tienes uno en Splitwise o Tricount, lo traes con sus gastos y sigues donde lo dejaste.',
      alt: 'Saldos de un grupo en Yala: quién debe a quién, ya simplificado.',
      name: 'Viaje a Cusco',
      rows: [
        { who: 'Ana te paga', amount: 'S/ 80.00 + $ 6.67' },
        { who: 'Beto te paga', amount: 'S/ 110.00 + $ 40.00' },
        { who: 'Beto paga a Ana', amount: 'S/ 30.00 + $ 33.33' },
      ],
      rowsNote: 'Así lo muestra la app en «Para quedar a mano», con cada moneda por separado.',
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
        media: 'dia-cafe', alt: 'Borrador de Starbucks en la Bandeja, con las etiquetas Apple Pay y Correo.',
      },
      {
        time: '13:30', title: 'Almuerzo, en efectivo',
        text: 'Lo escribes tú: «Almuerzo !res» y Yala propone la categoría. Pones el importe y guardas. También sale con un atajo de Siri.',
        media: 'dia-almuerzo', alt: 'Nuevo gasto en Yala: Almuerzo, S/ 24, con la categoría Restaurantes puesta.',
      },
      {
        time: '19:05', title: 'Compras de la semana',
        text: 'Llega el aviso de tu banco y lo guardas. Tus presupuestos se mueven solos y Yala te avisa antes de que alguno se pase.',
        media: 'dia-compras', alt: 'Presupuestos en Yala con su avance y lo que queda de cada uno.',
      },
      {
        time: '21:15', title: 'Cena con Carla, Martín y Rocío',
        text: 'Una foto de la boleta y cada uno sabe cuánto le toca. Sin crear un grupo, y aunque ellos no usen Yala.',
        media: 'dia-cena', alt: 'Reparto de una boleta en Yala: te deben S/ 175 y la parte de cada persona.',
      },
      {
        time: 'Fin de mes', title: 'Un número',
        text: 'Tu salud financiera sobre 100 y qué conviene mirar. Y si solo te importa lo que gastas, activas «Solo gastos» y Yala oculta saldos e ingresos.',
        media: 'dia-mes', alt: 'Tu salud financiera en Yala: 100, «Buena nota, pero hay algo que mirar».',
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
    sign: 'Quería una app que cupiera en el tiempo que tarda en llegar el vuelto. Por eso se llama Yala: «ya la hice».',
    name: 'Jürgen Schmidt',
    role: 'creador de Yala, Lima',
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
        title: 'Starbucks', meta: 'Today', amount: 'S/ 27.30', sources: ['Apple Pay'],
        note: 'You turn on a shortcut once. From then on, every Apple Pay payment leaves a draft in your Inbox.',
        guide: '/en/features/inbox/' },
      { name: 'Bank notification', how: 'With a shortcut, when it arrives.', plan: 'Free',
        title: 'Wong', meta: 'Today', amount: 'S/ 86.40', sources: ['Bank notice'],
        note: 'Another shortcut hands Yala your bank notification when it arrives. The alert text never leaves your iPhone: only the expense is saved to your Inbox.',
        guide: '/en/features/inbox/' },
      { name: 'Bank email', how: 'You forward the alert to your Yala address.', plan: 'Free, with a cloud account',
        title: 'Starbucks', meta: 'Today', amount: 'S/ 27.30', sources: ['Apple Pay', 'Email'],
        note: 'Yala gives you an address of your own. If that purchase already came in through Apple Pay, you see it once.',
        guide: '/en/features/bank-email/' },
      { name: 'Your AI', how: 'Claude, ChatGPT or Grok leave the draft.', plan: 'Free, with a cloud account',
        title: 'Team lunch', meta: 'Today', amount: 'S/ 42.50', sources: ['Claude'],
        note: 'You tell your assistant and the draft shows up in your Inbox with its label.',
        guide: '/en/features/your-ai/' },
      { name: 'Screenshot or photo', how: 'From the share menu.', plan: 'Pro',
        title: 'Transfer to Rosa', meta: 'Today · from a screenshot', amount: 'S/ 35.00', sources: [],
        note: 'You share the receipt screenshot or a photo and Yala reads it. The free plan includes 5 photos to try.',
        guide: '/en/features/read-payment-receipts/' },
      { name: 'Voice', how: 'You say it.', plan: 'Pro',
        title: 'Groceries', meta: 'Today · dictated', amount: 'S/ 50.00', sources: [],
        note: 'You say “I spent 50 on groceries” and it becomes a draft. The free plan includes 5 voice notes to try.',
        guide: '/en/features/voice-and-receipt-scanning/' },
    ],
    note: 'Yala never connects to your bank or reads your mail. It only sees what you hand it.',
    arrives: 'This is how it lands in your Inbox',
    showMe: 'Show me how',
  },
  shared: {
    h2: 'Who owes whom? Yala knows.',
    lede: 'The trip, the flat, the dinner. You log as usual and Yala splits it, simplifies the debts and tells you who to pay.',
    free: 'Everything in Shared is free.',
    modesLabel: 'Three ways to share',
    person: {
      tab: 'One person',
      text: 'You invite them with a link and keep the tab between the two of you. No group needed.',
      alt: 'Shared with one person in Yala: the expenses between you two and who owes whom.',
    },
    bill: {
      tab: 'One bill',
      text: 'In the app it is a photo. Yala reads the bill and you say who had what. It works with anyone, even if they do not use Yala.',
      alt: 'Video of the app: a bill is split among several people without creating a group.',
      place: 'Cevichería El Muelle',
      hint: 'This is the bill from the video. Try it here: tap a name to remove it from an item.',
      you: 'Your share (you paid)',
      owes: 'owes you',
      owed: 'You are owed',
      people: ['You', 'Carla', 'Martín', 'Rocío'],
      lines: [
        { item: 'Ceviche clásico', amount: 42, who: [0] },
        { item: 'Lomo saltado', amount: 48, who: [2] },
        { item: 'Ají de gallina', amount: 36, who: [1] },
        { item: 'Arroz con mariscos', amount: 45, who: [3] },
        { item: 'Chicha morada 1 L', amount: 24, who: [0, 1, 2, 3] },
        { item: 'Gaseosa 500 ml ×2', amount: 14, who: [1, 2] },
        { item: 'Leche de tigre para compartir', amount: 28, who: [0, 3] },
      ],
      currency: 'S/',
    },
    group: {
      tab: 'A group',
      text: 'For the trip or the house. If you already have one in Splitwise or Tricount, you bring it over with its expenses and pick up where you left off.',
      alt: 'Group balances in Yala: who owes whom, already simplified.',
      name: 'Viaje a Cusco',
      rows: [
        { who: 'Ana pays you', amount: 'S/ 80.00 + $ 6.67' },
        { who: 'Beto pays you', amount: 'S/ 110.00 + $ 40.00' },
        { who: 'Beto pays Ana', amount: 'S/ 30.00 + $ 33.33' },
      ],
      rowsNote: 'This is how the app shows it under “To settle up”, with each currency on its own.',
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
        media: 'dia-cafe', alt: 'Starbucks draft in the Inbox, tagged Apple Pay and Email.',
      },
      {
        time: '1:30', title: 'Lunch, paid in cash',
        text: 'You type it yourself: “Lunch !res” and Yala suggests the category. Add the amount and save. A Siri shortcut does it too.',
        media: 'dia-almuerzo', alt: 'New expense in Yala: Lunch, 24, with the Restaurants category set.',
      },
      {
        time: '7:05', title: 'Groceries for the week',
        text: 'Your bank alert arrives and you save it. Your budgets move on their own and Yala warns you before one runs over.',
        media: 'dia-compras', alt: 'Budgets in Yala with their progress and what is left of each.',
      },
      {
        time: '9:15', title: 'Dinner with Carla, Martín and Rocío',
        text: 'One photo of the bill and everyone knows their share. No group needed, even if they do not use Yala.',
        media: 'dia-cena', alt: 'A bill split in Yala: what you are owed and each person’s share.',
      },
      {
        time: 'Month end', title: 'One number',
        text: 'Your financial health out of 100 and what deserves a look. And if you only care about what you spend, turn on “Expenses only” and Yala hides balances and income.',
        media: 'dia-mes', alt: 'Your financial health in Yala: 100, “Good score, but something needs a look”.',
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
        { u: 'Log 42.50 for lunch with the team', a: 'Done. I left the draft in your Yala Inbox: S/ 42.50, “Team lunch”. Save it in the app.' },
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
    sign: 'I wanted an app that fit in the time it takes to get your change back. That is why it is called Yala: “ya la hice”, Spanish for “already done”.',
    name: 'Jürgen Schmidt',
    role: 'creator of Yala, Lima',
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
