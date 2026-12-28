// Las cinco páginas por función que se suman en el rediseño de diciembre de 2026 (antes eran seis).
// Mismas reglas que `seo.ts`: cada afirmación sale de la app (medido en 2.3.1 el 4-dic-2026; los pasos por Ajustes, en 2.4 el 28-dic) y solo existen
// en español e inglés. Se añaden al final de `features` para no mover las direcciones ya indexadas.
import type { Feature } from './seo';

export const newFeatures: Feature[] = [
  {
    id: 'inbox',
    slug: { es: 'bandeja', en: 'inbox' },
    plan: 'mixed',
    text: {
      es: {
        nav: 'La Bandeja',
        title: 'La Bandeja: tus gastos llegan solos y tú los guardas | Yala',
        description: 'La Bandeja de Yala junta los gastos que llegaron por Apple Pay, por el aviso o el correo de tu banco, por una captura, por voz o por tu IA. Los revisas y los guardas de un toque.',
        h1: 'Todo llega a un solo lugar. Tú le das a Guardar',
        lede: 'La Bandeja junta lo que Yala apuntó por ti. Cada gasto llega como borrador, con su origen a la vista, y no entra a tus cuentas hasta que lo guardas.',
        steps: [
          'Abre la Bandeja desde el Panel. El número sobre su ícono dice cuántos borradores te esperan.',
          'Revisa cada uno. Si le falta un dato, como la categoría, el borrador lo marca.',
          'Guarda los que están listos de un toque, o entra a uno para corregirlo.',
        ],
        details: [
          'Seis caminos llegan a la Bandeja: Apple Pay, el aviso del banco, el correo del banco, tu IA, una captura o foto y la voz.',
          'Cada borrador dice de dónde vino. Si la misma compra llegó por dos caminos, la ves una sola vez.',
          'La pestaña «De tu IA» separa lo que dejaron Claude, ChatGPT o Grok.',
          'Lo que no quieres guardar se archiva, y no cuenta en tus números.',
        ],
        planNote: 'La Bandeja, Apple Pay, el aviso y el correo del banco y Tu IA están en el plan Gratis. Leer capturas y fotos, y dictar, son de Yala Pro, con 5 de prueba.',
        faq: [
          { q: '¿Entra algo a mis cuentas sin que yo lo vea?', a: 'No. Todo queda como borrador hasta que lo revisas y lo guardas.' },
          { q: '¿Yala se conecta a mi banco para traer los gastos?', a: 'No. Solo ve lo que tú le pasas: un pago con Apple Pay, un aviso que reenvías o una captura que compartes.' },
        ],
      },
      en: {
        nav: 'The Inbox',
        title: 'The Inbox: your expenses arrive and you save them | Yala',
        description: 'The Yala Inbox gathers the expenses that came in through Apple Pay, your bank notification or email, a screenshot, your voice or your AI. You review them and save them in one tap.',
        h1: 'Everything lands in one place. You tap Save',
        lede: 'The Inbox gathers what Yala noted for you. Each expense arrives as a draft, with its source in view, and never touches your accounts until you save it.',
        steps: [
          'Open the Inbox from the dashboard. The number on its icon tells you how many drafts are waiting.',
          'Review each one. If something is missing, like the category, the draft flags it.',
          'Save the ready ones in one tap, or open one to fix it.',
        ],
        details: [
          'Six ways lead to the Inbox: Apple Pay, the bank notification, the bank email, your AI, a screenshot or photo, and voice.',
          'Each draft says where it came from. If the same purchase came in two ways, you see it once.',
          'The “From your AI” tab keeps what Claude, ChatGPT or Grok left.',
          'What you do not want to save gets archived and stays out of your numbers.',
        ],
        planNote: 'The Inbox, Apple Pay, the bank notification and email, and Your AI are in the Free plan. Reading screenshots and photos, and dictation, are Yala Pro, with 5 to try.',
        faq: [
          { q: 'Does anything reach my accounts without me seeing it?', a: 'No. Everything stays as a draft until you review and save it.' },
          { q: 'Does Yala connect to my bank to fetch expenses?', a: 'No. It only sees what you hand it: an Apple Pay payment, an alert you forward or a screenshot you share.' },
        ],
      },
    },
  },
  {
    id: 'bank-email',
    slug: { es: 'correo-del-banco', en: 'bank-email' },
    plan: 'free',
    text: {
      es: {
        nav: 'Correo del banco',
        title: 'Reenvía el aviso de tu banco y Yala lo anota | Yala',
        description: 'Yala te da una dirección de correo solo tuya. Reenvías ahí los avisos de consumo de tu banco y llegan a tu Bandeja como borradores, sin darle a nadie tus claves.',
        h1: 'Reenvía el aviso de tu banco y Yala lo anota',
        lede: 'Yala te da una dirección solo tuya. Reenvías ahí los avisos de tu banco y llegan a tu Bandeja como borradores, con importe y comercio.',
        steps: [
          'En Ajustes, «Integraciones», abre «Correos» y toca «Empezar». La guía te da tu dirección de Yala.',
          'En la web de tu correo (Gmail, Outlook o iCloud Mail), crea un filtro o una regla que reenvíe a esa dirección los avisos de consumo de tu banco.',
          'Cada aviso llega a tu Bandeja como borrador. Lo revisas y lo guardas.',
        ],
        details: [
          'Yala no entra a tu correo ni a tu banco: solo lee lo que llega a esa dirección.',
          'Funciona con tu cuenta de Yala.',
          'Si la misma compra ya había llegado por Apple Pay, la ves una sola vez.',
          'Para dejar de usarlo, borras el filtro o la regla en tu correo.',
        ],
        planNote: 'El correo del banco está en el plan Gratis. Pide tu cuenta de Yala.',
        faq: [
          { q: '¿Yala lee todo mi correo?', a: 'No. Solo recibe los mensajes que tu regla reenvía a tu dirección de Yala. El resto de tu correo no sale de tu buzón.' },
          { q: '¿Sirve con mi banco?', a: 'Sirve si tu banco te manda un correo por cada consumo. Si a un aviso le falta un dato, el borrador lo marca y tú lo completas.' },
        ],
      },
      en: {
        nav: 'Bank email',
        title: 'Forward your bank alert and Yala logs it | Yala',
        description: 'Yala gives you an email address of your own. You forward your bank’s purchase alerts there and they land in your Inbox as drafts, without giving anyone your credentials.',
        h1: 'Forward your bank alert and Yala logs it',
        lede: 'Yala gives you an address of your own. You forward your bank alerts there and they land in your Inbox as drafts, with amount and merchant.',
        steps: [
          'In Settings, “Integrations”, open “Emails” and tap “Start”. The guide gives you your Yala address.',
          'In your mail on the web (Gmail, Outlook or iCloud Mail), create a filter or a rule that forwards your bank’s purchase alerts to that address.',
          'Each alert lands in your Inbox as a draft. You review it and save it.',
        ],
        details: [
          'Yala never gets into your mail or your bank: it only reads what arrives at that address.',
          'It runs on your Yala account.',
          'If the same purchase already came in through Apple Pay, you see it once.',
          'To stop using it, delete the filter or the rule in your mail.',
        ],
        planNote: 'Bank email is in the Free plan. It needs your Yala account.',
        faq: [
          { q: 'Does Yala read all my email?', a: 'No. It only receives the messages your rule forwards to your Yala address. The rest of your mail never leaves your mailbox.' },
          { q: 'Does it work with my bank?', a: 'It works if your bank emails you about each purchase. If an alert is missing a detail, the draft flags it and you fill it in.' },
        ],
      },
    },
  },
  {
    id: 'your-ai',
    slug: { es: 'tu-ia', en: 'your-ai' },
    plan: 'free',
    text: {
      es: {
        nav: 'Tu IA',
        title: 'Conecta Claude, ChatGPT o Grok a tus gastos | Yala',
        description: 'Conecta a Yala el asistente que ya usas: Claude, ChatGPT o Grok. Le preguntas por tus números o le pides que anote un gasto, y el borrador aparece en tu Bandeja.',
        h1: 'Usa la IA que ya tienes',
        lede: 'Conectas Claude, ChatGPT o Grok a Yala una vez. Desde ahí le preguntas por tus números o le pides que anote un gasto, sin abrir la app.',
        steps: [
          'En Ajustes, «Integraciones», elige Claude, ChatGPT o Grok, toca «Empezar» y copia la dirección de Yala.',
          'En Claude, ChatGPT o Grok, añade un conector llamado «Yala» con esa dirección e inicia sesión con Apple o Google.',
          'Pídele que anote un gasto. El borrador aparece en tu Bandeja, en la pestaña «De tu IA».',
        ],
        details: [
          'Tu asistente lee tus cuentas, registros, presupuestos y pagos recurrentes, y deja borradores. No cambia ni borra nada, ni ve lo que llevas en Compartido.',
          'Tú decides si guardas lo que dejó.',
          'En ChatGPT hace falta un plan de pago de ChatGPT.',
          'Cada borrador dice qué asistente lo dejó.',
          'Lo desconectas cuando quieras desde Ajustes.',
        ],
        planNote: 'Tu IA está en el plan Gratis de Yala. Pide tu cuenta de Yala.',
        faq: [
          { q: '¿En qué se diferencia de Yala IA?', a: 'Tu IA es el asistente que ya usas fuera de Yala, conectado a tus datos. Yala IA es el asistente dentro de la app y es parte de Yala Pro.' },
          { q: '¿Mi asistente puede borrar o cambiar mis registros?', a: 'No. Puede leer y dejar borradores en tu Bandeja. Guardar o descartar lo haces tú en la app.' },
        ],
      },
      en: {
        nav: 'Your AI',
        title: 'Connect Claude, ChatGPT or Grok to your expenses | Yala',
        description: 'Connect the assistant you already use to Yala: Claude, ChatGPT or Grok. Ask about your numbers or have it log an expense, and the draft shows up in your Inbox.',
        h1: 'Use the AI you already have',
        lede: 'You connect Claude, ChatGPT or Grok to Yala once. From then on you ask about your numbers or have it log an expense, without opening the app.',
        steps: [
          'In Settings, “Integrations”, pick Claude, ChatGPT or Grok, tap “Start” and copy the Yala address.',
          'In Claude, ChatGPT or Grok, add a connector named “Yala” with that address and sign in with Apple or Google.',
          'Ask it to log an expense. The draft shows up in your Inbox, under “From your AI”.',
        ],
        details: [
          'Your assistant reads your accounts, records, budgets and recurring payments, and leaves drafts. It never changes or deletes anything, and it cannot see what you keep in Shared.',
          'You decide whether to save what it left.',
          'ChatGPT requires a paid ChatGPT plan.',
          'Each draft says which assistant left it.',
          'You can disconnect it anytime from Settings.',
        ],
        planNote: 'Your AI is in Yala’s Free plan. It needs your Yala account.',
        faq: [
          { q: 'How is it different from Yala AI?', a: 'Your AI is the assistant you already use outside Yala, connected to your data. Yala AI is the assistant inside the app and is part of Yala Pro.' },
          { q: 'Can my assistant delete or change my records?', a: 'No. It can read and leave drafts in your Inbox. Saving or discarding is up to you, in the app.' },
        ],
      },
    },
  },
  {
    id: 'split-bill',
    slug: { es: 'dividir-una-boleta', en: 'split-a-bill' },
    plan: 'free',
    text: {
      es: {
        nav: 'Dividir una boleta',
        title: 'Divide una boleta sin crear un grupo | Yala',
        description: 'Fotografía la boleta y Yala lee las líneas. Dices quién consumió qué, por igual o línea por línea, y cada uno sabe cuánto pone. Sin crear un grupo.',
        h1: 'Divide esta boleta. Sin crear un grupo',
        lede: 'Para la cena de hoy no hace falta montar nada. Una foto de la boleta, dices quién consumió qué y Yala calcula cuánto pone cada uno.',
        steps: [
          'En Compartido, toca «Dividir una boleta» y tómale una foto, o elígela de tus fotos.',
          'Escribe entre quiénes se reparte. Yala lee la boleta y eliges: por igual o personalizado, gasto por gasto.',
          'Yala calcula cuánto le toca a cada uno. Compartes la imagen del reparto y registras solo tu parte.',
        ],
        details: [
          'Sirve con quien sea, aunque no use Yala: sumas a cada persona por su nombre.',
          'Repartes por igual o gasto por gasto. También puedes escribir cómo dividirlo y Yala lo arma.',
          'No necesitas un grupo: sirve para una sola cuenta.',
          'Si la boleta no se lee, escribes el total y se reparte por igual.',
        ],
        planNote: 'Dividir una boleta está en el plan Gratis. Leer boletas con foto tiene un tope diario, más alto en Yala Pro.',
        faq: [
          { q: '¿Los demás necesitan Yala?', a: 'No. Los sumas por su nombre, tengan Yala o no, y les mandas la imagen con el reparto. Tú registras solo tu parte.' },
          { q: '¿Y si Yala lee mal una línea?', a: 'La corriges antes de repartir. Nada se guarda sin que lo confirmes.' },
        ],
      },
      en: {
        nav: 'Split a bill',
        title: 'Split a bill without creating a group | Yala',
        description: 'Take a photo of the bill and Yala reads the lines. You say who had what, evenly or line by line, and everyone knows their share. No group needed.',
        h1: 'Split this bill. No group needed',
        lede: 'Tonight’s dinner needs no setup. One photo of the bill, you say who had what and Yala works out each share.',
        steps: [
          'In Shared, tap “Split a bill” and take a photo of it, or pick it from your photos.',
          'Type who it is split among. Yala reads the bill and you choose: evenly or custom, item by item.',
          'Yala works out each person’s share. You send the split as an image and log only your part.',
        ],
        details: [
          'It works with anyone, even if they do not use Yala: you add each person by name.',
          'Split evenly or item by item. You can also type how to split it and Yala sets it up.',
          'You do not need a group: it works for a single bill.',
          'If the bill cannot be read, you type the total and it is split evenly.',
        ],
        planNote: 'Splitting a bill is in the Free plan. Reading bills from a photo has a daily cap, higher on Yala Pro.',
        faq: [
          { q: 'Do the others need Yala?', a: 'No. You add them by name, whether they use Yala or not, and send them the image with the split. You log only your part.' },
          { q: 'What if Yala misreads a line?', a: 'You fix it before splitting. Nothing is saved until you confirm.' },
        ],
      },
    },
  },
  {
    id: 'expenses-only',
    slug: { es: 'solo-gastos', en: 'expenses-only' },
    plan: 'free',
    text: {
      es: {
        nav: 'Solo gastos',
        title: 'Solo gastos: lleva lo que gastas, sin saldos ni ingresos | Yala',
        description: '¿No quieres llevar saldos ni ingresos? Con «Solo gastos» Yala muestra únicamente lo que gastas: cuánto, en qué y cómo vas frente a tus presupuestos.',
        h1: 'Solo lo que gastas',
        lede: 'No todo el mundo quiere cuadrar saldos. Activas «Solo gastos» y Yala deja de mostrar saldos e ingresos: ves cuánto gastas, en qué y cómo vas.',
        steps: [
          'En Ajustes, «Cómo usas Yala», activa «Solo gastos».',
          'Yala oculta ingresos, transferencias y saldos en toda la app.',
          'Sigues anotando igual. Si un día quieres ver saldos, lo apagas.',
        ],
        details: [
          'Tus datos no se borran: solo cambia lo que se muestra.',
          'Los presupuestos y sus alertas siguen funcionando.',
          'Los gastos se ven sin el signo menos.',
        ],
        planNote: '«Solo gastos» está en el plan Gratis.',
        faq: [
          { q: '¿Pierdo mis ingresos si lo activo?', a: 'No. Siguen guardados y vuelven a verse cuando lo apagas.' },
        ],
      },
      en: {
        nav: 'Expenses only',
        title: 'Expenses only: track what you spend, no balances or income | Yala',
        description: 'Do not want to track balances or income? With “Expenses only” Yala shows just what you spend: how much, on what and how you are doing against your budgets.',
        h1: 'Only what you spend',
        lede: 'Not everyone wants to reconcile balances. Turn on “Expenses only” and Yala stops showing balances and income: you see how much you spend, on what and how you are doing.',
        steps: [
          'In Settings, “How you use Yala”, turn on “Expenses only”.',
          'Yala hides income, transfers and balances across the app.',
          'You keep logging the same way. If you ever want balances back, turn it off.',
        ],
        details: [
          'Your data is not deleted: only what is shown changes.',
          'Budgets and their alerts keep working.',
          'Expenses are shown without the minus sign.',
        ],
        planNote: '“Expenses only” is in the Free plan.',
        faq: [
          { q: 'Do I lose my income if I turn it on?', a: 'No. It stays saved and shows again when you turn it off.' },
        ],
      },
    },
  },
];

/** La captura o el clip de cada página por función (carpeta `public/media/v4`). */
export const FEATURE_MEDIA: Record<string, { name: string; kind: 'img' | 'video' }> = {
  log: { name: 'anotar', kind: 'video' },
  // Lo que Yala lee de una captura llega a la Bandeja como borrador.
  screenshots: { name: 'bandeja', kind: 'img' },
  'voice-photo': { name: 'voz-foto', kind: 'img' },
  'yala-ia': { name: 'yala-ia', kind: 'img' },
  // El clip recorre la salud financiera, los presupuestos y el detalle de uno.
  budgets: { name: 'fin-de-mes', kind: 'video' },
  groups: { name: 'saldos', kind: 'video' },
  inbox: { name: 'hero-bandeja', kind: 'video' },
  'bank-email': { name: 'correo-banco', kind: 'img' },
  // La pestaña «De tu IA» de la Bandeja, con los borradores que dejaron Claude y ChatGPT.
  'your-ai': { name: 'bandeja-ia', kind: 'img' },
  'split-bill': { name: 'boleta', kind: 'video' },
  'expenses-only': { name: 'solo-gastos', kind: 'img' },
};
