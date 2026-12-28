// La ayuda, por temas (rediseño de diciembre de 2026). Una sola lista de dudas para todo el sitio:
// sustituye a las nueve de la página de ayuda anterior y a las catorce de /preguntas-frecuentes/.
// Cada respuesta se puede señalar en la app. Fuera: «reportes avanzados», «respuesta rápida» y «soporte
// personalizado», que eran promesas sin respaldo.
import type { CopyLang } from './site';
import { copyLang, paths } from './site';
import { faqPageNode } from './seoJsonLd';

export interface Qa { q: string; a: string }
export interface Topic { id: string; title: string; text: string; items: Qa[] }

export interface HelpCopy {
  meta: { title: string; description: string };
  h1: string;
  lede: string;
  searchLabel: string;
  searchPlaceholder: string;
  topicsLabel: string;
  empty: string;
  guides: { title: string; text: string; link: string };
  contact: { title: string; text: string };
  topics: Topic[];
}

const es: HelpCopy = {
  meta: {
    title: 'Ayuda de Yala: dudas, guías y contacto',
    description: 'Respuestas cortas sobre Yala: la Bandeja y el correo del banco, compartir gastos, tu propia IA, Pro y pagos, y dónde viven tus datos. Con guías paso a paso.',
  },
  h1: '¿En qué te ayudamos?',
  lede: 'Respuestas cortas, ordenadas por tema. Si no está la tuya, nos escribes.',
  searchLabel: 'Buscar en la ayuda',
  searchPlaceholder: 'Busca: reenviar correo, saldar, cancelar Pro',
  topicsLabel: 'Temas',
  empty: 'No encontramos esa duda. Prueba con otra palabra o escríbenos.',
  guides: {
    title: 'Guías paso a paso',
    text: 'Las funciones con más pasos, en video corto y en PDF para imprimir o reenviar.',
    link: 'Ver las guías',
  },
  contact: {
    title: '¿No está tu duda?',
    text: 'Escríbenos a',
  },
  topics: [
    {
      id: 'empezar', title: 'Empezar', text: 'Qué es Yala y dónde funciona',
      items: [
        { q: '¿Qué es Yala?', a: 'Yala es una app de finanzas personales para iPhone. Tus gastos llegan a una Bandeja o los anotas en dos toques, armas presupuestos con alertas y ves a dónde se va tu dinero. Está hecha en Lima, Perú, y está en la App Store desde marzo de 2026.' },
        { q: '¿Funciona en Android o en la computadora?', a: 'De momento Yala funciona en iPhone, con iOS 26 o superior.' },
        { q: '¿Funciona sin internet?', a: 'Sí. Anotar, presupuestos, gráficos y widgets van sin conexión. Internet hace falta para sincronizar, para Compartido, para los tipos de cambio y para Yala IA.' },
        { q: '¿Puedo usar varias monedas?', a: 'Sí. Yala maneja más de 50 divisas y muestra los totales en tu moneda principal con el tipo de cambio.' },
        { q: '¿Puedo ver solo mis gastos, sin saldos ni ingresos?', a: 'Sí. En Ajustes, «Cómo usas Yala», activas «Solo gastos» y Yala oculta ingresos, transferencias y saldos. Tus datos no se borran y lo apagas cuando quieras.' },
      ],
    },
    {
      id: 'compartido', title: 'Compartido', text: 'Personas, boletas y grupos',
      items: [
        { q: '¿Compartir gastos cuesta?', a: 'No. Compartido es gratis completo: con una persona, con una boleta o con un grupo. Leer boletas con foto tiene un tope diario, más alto en Pro.' },
        { q: '¿Tengo que crear un grupo para dividir una cuenta?', a: 'No. Puedes compartir con una sola persona, a la que invitas con un enlace, o dividir una boleta en el momento sin crear nada.' },
        { q: '¿Cómo divido una boleta?', a: 'Le tomas una foto, Yala la lee y tú dices quién consumió qué. Repartes por igual o gasto por gasto, con quien sea, aunque no use Yala. Tú registras solo tu parte.' },
        { q: '¿Cómo se salda una deuda?', a: 'Desde el saldo con esa persona o desde el grupo. Puedes saldar todo o solo una parte.' },
        { q: '¿Puedo traer mi grupo de Splitwise o Tricount?', a: 'Sí. Importas el archivo que exporta esa app y el grupo llega con sus gastos, para seguir donde lo dejaste.' },
        { q: '¿Quién ve los importes?', a: 'Solo las personas con las que compartes. La página de invitación no muestra ningún importe.' },
      ],
    },
    {
      id: 'bandeja', title: 'Bandeja y correo del banco', text: 'Apple Pay, avisos y reenvío',
      items: [
        { q: '¿Yala entra a mi banco o a mi correo?', a: 'No. Yala no se conecta a tu banco ni te pide claves. De tu correo solo ve los avisos que tú reenvías a la dirección que te da la app.' },
        { q: '¿Entra algo a mis cuentas sin que yo lo vea?', a: 'No. Todo lo que llega queda como borrador en la Bandeja hasta que lo revisas y lo guardas.' },
        { q: '¿Cómo hago que un pago con Apple Pay llegue solo?', a: 'Activas un atajo una vez, con la guía que trae la app en Ajustes, «Integraciones», «Apple Pay». Desde ahí, cada pago deja su borrador en tu Bandeja.' },
        { q: '¿Cómo reenvío los avisos de mi banco?', a: 'En Ajustes, «Integraciones», abres «Correos» y Yala te da una dirección solo tuya. En la web de tu correo creas un filtro o una regla que reenvíe ahí los avisos de tu banco. Es gratis y funciona con tu cuenta de Yala.' },
        { q: '¿Qué pasa si la misma compra llega dos veces?', a: 'Si llega por Apple Pay y por el correo del banco, Yala la junta en un solo borrador. Si no era la misma, los separas.' },
      ],
    },
    {
      id: 'tu-ia', title: 'Tu IA', text: 'Claude, ChatGPT o Grok, y Yala IA',
      items: [
        { q: '¿Puedo usar mi propia IA?', a: 'Sí. Conectas Claude, ChatGPT o Grok desde Ajustes, «Integraciones», y le pides que anote o que te diga cómo vas. Es gratis y pide tu cuenta de Yala.' },
        { q: '¿Qué puede hacer mi asistente con mis datos?', a: 'Leer tus cuentas, registros, presupuestos y pagos recurrentes para responderte, y dejar borradores en tu Bandeja. No cambia ni borra nada, ni ve lo que llevas en Compartido.' },
        { q: '¿Cómo la desconecto?', a: 'Desde Ajustes, cuando quieras. Al desconectarla deja de tener acceso.' },
        { q: '¿Qué es Yala IA?', a: 'Es el asistente dentro de la app, parte de Yala Pro. Conoce tus números y responde en lenguaje normal. Solo funciona si la activas, y antes te decimos qué comparte.' },
      ],
    },
    {
      id: 'pro', title: 'Pro y pagos', text: 'Prueba, cobros y cancelar',
      items: [
        { q: '¿Cuánto cuesta Yala?', a: 'Se descarga sin pagar y tiene un plan Gratis sin fecha de vencimiento. Yala Pro cuesta S/ 12.90 al mes o S/ 99.90 al año en Perú; en otros países la App Store muestra el precio local. Pro tiene un mes de prueba gratis.' },
        { q: '¿Qué incluye el plan Gratis y qué agrega Yala Pro?', a: 'Gratis: anotar a mano, con atajos de Siri y widgets, 4 cuentas, 3 presupuestos con alertas, Compartido completo, Apple Pay y correo del banco en tu Bandeja, Tu IA, más de 50 divisas, e importar y exportar. Pro agrega dictar, leer recibos, capturas y PDF, Yala IA, resúmenes de tu mes con IA, cuentas y presupuestos sin límite, temas Pro e íconos premium.' },
        { q: '¿Cómo cancelo Pro?', a: 'Desde las suscripciones de tu cuenta de Apple, en los ajustes del iPhone. El cobro lo gestiona la App Store.' },
        { q: '¿Y si dejo de pagar Pro?', a: 'No pierdes nada: tus datos se quedan y solo se apagan las funciones Pro.' },
      ],
    },
    {
      id: 'tus-datos', title: 'Tus datos', text: 'Dónde viven, exportar y eliminar',
      items: [
        { q: '¿Dónde se guardan mis datos?', a: 'Tú eliges: en tu iPhone y tu iCloud privado, sin cuenta de Yala, o en tu cuenta de Yala, con inicio de sesión de Apple o Google. No hay contraseña de Yala.' },
        { q: '¿Qué información sale de mi teléfono?', a: 'Sale información si eliges tu cuenta de Yala o usas Compartido, si activas Yala IA, la voz o la foto (te avisamos antes), si reenvías avisos al correo del banco o conectas tu IA, para consultar tipos de cambio y en una analítica mínima sin tus datos financieros. El detalle está en la política de privacidad.' },
        { q: '¿Qué pasa si cambio de teléfono?', a: 'Con tu iCloud privado, configura el nuevo iPhone con la misma cuenta de iCloud y todo estará ahí. Con tu cuenta de Yala, inicia sesión con la misma cuenta de Apple o Google y tus datos vuelven.' },
        { q: '¿Puedo llevarme mis datos?', a: 'Cuando quieras, en CSV o Excel, desde la app. Exportar todo está en el plan Gratis.' },
        { q: '¿Cómo elimino mi cuenta?', a: 'Desde Ajustes. Eliminarla borra tus datos de la app y los que guardan nuestros servidores.' },
        { q: '¿Yala da asesoría financiera?', a: 'No. Yala te ayuda a registrar y entender tu dinero; no recomienda inversiones ni productos financieros.' },
      ],
    },
  ],
};

const en: HelpCopy = {
  meta: {
    title: 'Yala Help: questions, guides and contact',
    description: 'Short answers about Yala: the Inbox and bank email, sharing expenses, your own AI, Pro and payments, and where your data lives. With step-by-step guides.',
  },
  h1: 'How can we help?',
  lede: 'Short answers, sorted by topic. If yours is missing, write to us.',
  searchLabel: 'Search help',
  searchPlaceholder: 'Search: forward email, settle up, cancel Pro',
  topicsLabel: 'Topics',
  empty: 'We could not find that one. Try another word or write to us.',
  guides: {
    title: 'Step-by-step guides',
    text: 'The features with the most steps, as a short video and as a PDF to print or forward.',
    link: 'See the guides',
  },
  contact: {
    title: 'Question not here?',
    text: 'Write to us at',
  },
  topics: [
    {
      id: 'empezar', title: 'Getting started', text: 'What Yala is and where it runs',
      items: [
        { q: 'What is Yala?', a: 'Yala is a personal finance app for iPhone. Your expenses land in an Inbox or you log them in two taps, you set budgets with alerts and you see where your money goes. It is made in Lima, Peru, and has been on the App Store since March 2026.' },
        { q: 'Does it work on Android or on a computer?', a: 'For now Yala runs on iPhone, with iOS 26 or later.' },
        { q: 'Does it work offline?', a: 'Yes. Logging, budgets, charts and widgets work offline. You need internet to sync, for Shared, for exchange rates and for Yala AI.' },
        { q: 'Can I use several currencies?', a: 'Yes. Yala handles more than 50 currencies and shows totals in your main currency using the exchange rate.' },
        { q: 'Can I see only my expenses, without balances or income?', a: 'Yes. In Settings, “How you use Yala”, turn on “Expenses only” and Yala hides income, transfers and balances. Your data is not deleted and you can turn it off anytime.' },
      ],
    },
    {
      id: 'compartido', title: 'Shared', text: 'People, bills and groups',
      items: [
        { q: 'Does sharing expenses cost anything?', a: 'No. Shared is entirely free: with one person, with a bill or with a group. Reading bills from a photo has a daily cap, higher on Pro.' },
        { q: 'Do I need a group to split a bill?', a: 'No. You can share with a single person, invited with a link, or split one bill on the spot without creating anything.' },
        { q: 'How do I split a bill?', a: 'You take a photo, Yala reads it and you say who had what. Split evenly or item by item, with anyone, even if they do not use Yala. You log only your part.' },
        { q: 'How do I settle a debt?', a: 'From your balance with that person or from the group. You can settle everything or just part of it.' },
        { q: 'Can I bring my group from Splitwise or Tricount?', a: 'Yes. You import the file that app exports and the group arrives with its expenses, so you pick up where you left off.' },
        { q: 'Who sees the amounts?', a: 'Only the people you share with. The invitation page never shows an amount.' },
      ],
    },
    {
      id: 'bandeja', title: 'Inbox and bank email', text: 'Apple Pay, alerts and forwarding',
      items: [
        { q: 'Does Yala get into my bank or my email?', a: 'No. Yala never connects to your bank or asks for credentials. From your email it only sees the alerts you forward to the address the app gives you.' },
        { q: 'Does anything reach my accounts without me seeing it?', a: 'No. Everything that arrives stays as a draft in the Inbox until you review and save it.' },
        { q: 'How do I get Apple Pay payments to arrive on their own?', a: 'You turn on a shortcut once, with the guide in Settings, “Integrations”, “Apple Pay”. From then on, every payment leaves a draft in your Inbox.' },
        { q: 'How do I forward my bank alerts?', a: 'In Settings, “Integrations”, you open “Emails” and Yala gives you an address of your own. In your mail on the web you create a filter or a rule that forwards your bank alerts there. It is free and runs on your Yala account.' },
        { q: 'What if the same purchase arrives twice?', a: 'If it arrives through Apple Pay and through the bank email, Yala merges it into one draft. If it was not the same, you split them.' },
      ],
    },
    {
      id: 'tu-ia', title: 'Your AI', text: 'Claude, ChatGPT or Grok, and Yala AI',
      items: [
        { q: 'Can I use my own AI?', a: 'Yes. You connect Claude, ChatGPT or Grok from Settings, “Integrations”, and ask it to log or to tell you how you are doing. It is free and needs your Yala account.' },
        { q: 'What can my assistant do with my data?', a: 'Read your accounts, records, budgets and recurring payments to answer you, and leave drafts in your Inbox. It never changes or deletes anything, and it cannot see what you keep in Shared.' },
        { q: 'How do I disconnect it?', a: 'From Settings, anytime. Once disconnected it no longer has access.' },
        { q: 'What is Yala AI?', a: 'It is the assistant inside the app, part of Yala Pro. It knows your numbers and answers in plain language. It only works if you turn it on, and we tell you what it shares first.' },
      ],
    },
    {
      id: 'pro', title: 'Pro and payments', text: 'Trial, billing and cancelling',
      items: [
        { q: 'How much does Yala cost?', a: 'It is free to download and has a Free plan with no end date. Yala Pro costs S/ 12.90 a month or S/ 99.90 a year in Peru; in other countries the App Store shows the local price. Pro comes with a one-month free trial.' },
        { q: 'What does the Free plan include and what does Yala Pro add?', a: 'Free: logging by hand, with Siri shortcuts and widgets, 4 accounts, 3 budgets with alerts, all of Shared, Apple Pay and bank email in your Inbox, Your AI, more than 50 currencies, and import and export. Pro adds dictation, reading receipts, screenshots and PDFs, Yala AI, AI summaries of your month, unlimited accounts and budgets, Pro themes and premium icons.' },
        { q: 'How do I cancel Pro?', a: 'From the subscriptions of your Apple account, in iPhone Settings. Billing is handled by the App Store.' },
        { q: 'What if I stop paying for Pro?', a: 'You lose nothing: your data stays and only the Pro features turn off.' },
      ],
    },
    {
      id: 'tus-datos', title: 'Your data', text: 'Where it lives, exporting and deleting',
      items: [
        { q: 'Where is my data stored?', a: 'You choose: on your iPhone and your private iCloud, with no Yala account, or in your Yala account, signing in with Apple or Google. There is no Yala password.' },
        { q: 'What information leaves my phone?', a: 'Information leaves the phone if you choose your Yala account or use Shared, if you turn on Yala AI, voice or photo (we tell you first), if you forward alerts to the bank email or connect your AI, to look up exchange rates, and in minimal analytics without your financial data. Details are in the privacy policy.' },
        { q: 'What happens if I switch phones?', a: 'With your private iCloud, set up the new iPhone with the same iCloud account and everything will be there. With your Yala account, sign in with the same Apple or Google account and your data comes back.' },
        { q: 'Can I take my data with me?', a: 'Anytime, as CSV or Excel, from the app. Exporting everything is in the Free plan.' },
        { q: 'How do I delete my account?', a: 'From Settings. Deleting it erases your data from the app and what our servers store.' },
        { q: 'Does Yala give financial advice?', a: 'No. Yala helps you record and understand your money; it does not recommend investments or financial products.' },
      ],
    },
  ],
};

const help: Record<CopyLang, HelpCopy> = { es, en };

export const getHelp = (lang: CopyLang): HelpCopy => help[lang];

/** Todas las dudas como FAQPage, para buscadores y lectores de IA. */
export const helpJsonLd = (lang: string) => {
  const c = copyLang(lang);
  const url = `https://yala-app.pe${paths(lang).support}`;
  return [faqPageNode(url, c, help[c].topics.flatMap((t) => t.items))];
};
