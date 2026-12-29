/**
 * Los textos de la Gota (la mascota): el interruptor de Ajustes, cómo la nombra un lector de pantalla y los vacíos de la
 * maqueta aprobada (28-dic-2026). «Yala IA» no se traduce. `mostrarGota` es `mascotavacios.ajustes.mostrar` de la app y
 * `estadisticas.texto`, `mascotavacios.vacio.saldo`; `grupos` sale de `mascotagrupos.empezar`.
 */
import { deArea, type PorIdioma } from "./comun";

interface TextoVacio {
  titulo: string;
  texto: string;
}

const ES = {
  mostrarGota: "Mostrar a Yala IA",
  mostrarGotaDetalle: "La mascota que te da consejos y te acompaña cuando no hay nada que ver.",
  dice: "Yala IA te dice",
  vacios: {
    registros: { titulo: "Aquí se guardan tus registros", texto: "Anota el primero y te muestro en qué se va tu dinero." },
    presupuestos: { titulo: "Ponle un tope a lo que quieras cuidar", texto: "Con un presupuesto te aviso antes de que te pases." },
    pagos: { titulo: "Anota una vez lo que pagas cada mes", texto: "Con tus pagos fijos te recuerdo antes de cada vencimiento." },
    cuotas: { titulo: "Sin compras en cuotas", texto: "Cuando compres algo en cuotas, aquí verás cuánto suma cada mes." },
    metas: { titulo: "¿Para qué quieres ahorrar?", texto: "Crea una meta y te digo cuánto guardar cada mes." },
    grupos: { titulo: "Divide gastos con quien quieras", texto: "Yo llevo la cuenta de quién puso qué." },
    cuentasClaras: { titulo: "Cuentas claras", texto: "Nadie debe nada en este grupo." },
    reportes: { titulo: "Tu primer reporte sale con tu primer mes", texto: "Registra lo de este mes y aquí lo comparas con el siguiente." },
    estadisticas: { titulo: "Todavía no hay nada que medir", texto: "Aquí verás cómo va tu saldo cuando registres tu primer gasto." },
  } satisfies Record<string, TextoVacio>,
};
type Mascota = typeof ES;
/** Los vacíos con texto propio. */
export type VacioDe = keyof Mascota["vacios"];

const ES_AR: Mascota = {
  ...ES,
  vacios: {
    ...ES.vacios,
    registros: { titulo: "Acá se guardan tus registros", texto: "Anotá el primero y te muestro en qué se va tu plata." },
    presupuestos: { titulo: "Ponele un tope a lo que quieras cuidar", texto: "Con un presupuesto te aviso antes de que te pases." },
    pagos: { titulo: "Anotá una vez lo que pagás cada mes", texto: "Con tus pagos fijos te recuerdo antes de cada vencimiento." },
    cuotas: { titulo: "Sin compras en cuotas", texto: "Cuando compres algo en cuotas, acá vas a ver cuánto suma cada mes." },
    metas: { titulo: "¿Para qué querés ahorrar?", texto: "Creá una meta y te digo cuánto guardar cada mes." },
    grupos: { titulo: "Dividí gastos con quien quieras", texto: "Yo llevo la cuenta de quién puso qué." },
    reportes: { titulo: "Tu primer reporte sale con tu primer mes", texto: "Registrá lo de este mes y acá lo comparás con el siguiente." },
    estadisticas: { titulo: "Todavía no hay nada que medir", texto: "Acá vas a ver cómo va tu saldo cuando registres tu primer gasto." },
  },
};

const EN: Mascota = {
  mostrarGota: "Show Yala IA",
  mostrarGotaDetalle: "The mascot that gives you tips and keeps you company when there's nothing to see.",
  dice: "Yala IA says",
  vacios: {
    registros: { titulo: "Your records live here", texto: "Log the first one and I'll show you where your money goes." },
    presupuestos: { titulo: "Set a limit on what you want to watch", texto: "With a budget, I'll let you know before you go over." },
    pagos: { titulo: "Log what you pay every month just once", texto: "With your scheduled payments, I'll remind you before each due date." },
    cuotas: { titulo: "No installment purchases", texto: "When you buy something in installments, you'll see here how much it adds each month." },
    metas: { titulo: "What do you want to save for?", texto: "Create a goal and I'll tell you how much to set aside each month." },
    grupos: { titulo: "Split expenses with anyone you like", texto: "I'll keep track of who paid for what." },
    cuentasClaras: { titulo: "All settled up", texto: "Nobody owes anything in this group." },
    reportes: { titulo: "Your first report comes with your first month", texto: "Log this month's records and compare them here with the next." },
    estadisticas: { titulo: "Nothing to measure yet", texto: "Here you'll see how your balance is doing once you log your first expense." },
  },
};

const EN_GB: Mascota = {
  ...EN,
  vacios: { ...EN.vacios, cuotas: { titulo: "No instalment purchases", texto: "When you buy something in instalments, you'll see here how much it adds each month." } },
};

const PT_BR: Mascota = {
  mostrarGota: "Mostrar a Yala IA",
  mostrarGotaDetalle: "A mascote que dá dicas e faz companhia quando não há nada para ver.",
  dice: "A Yala IA diz",
  vacios: {
    registros: { titulo: "Seus registros ficam aqui", texto: "Anote o primeiro e eu mostro para onde vai seu dinheiro." },
    presupuestos: { titulo: "Defina um limite para o que você quer cuidar", texto: "Com um orçamento, eu aviso antes de você passar do limite." },
    pagos: { titulo: "Anote uma vez o que você paga todo mês", texto: "Com seus pagamentos agendados, eu lembro você antes de cada vencimento." },
    cuotas: { titulo: "Sem compras parceladas", texto: "Quando você parcelar uma compra, aqui verá quanto ela soma a cada mês." },
    metas: { titulo: "Para que você quer economizar?", texto: "Crie uma meta e eu digo quanto guardar por mês." },
    grupos: { titulo: "Divida gastos com quem quiser", texto: "Eu cuido da conta de quem pagou o quê." },
    cuentasClaras: { titulo: "Contas claras", texto: "Ninguém deve nada neste grupo." },
    reportes: { titulo: "Seu primeiro relatório sai com seu primeiro mês", texto: "Registre os gastos deste mês e compare aqui com o próximo." },
    estadisticas: { titulo: "Ainda não há nada para medir", texto: "Aqui você vai ver como está seu saldo quando registrar seu primeiro gasto." },
  },
};

export const TEXTOS: PorIdioma<Mascota> = {
  es: ES,
  "es-419": ES,
  "es-AR": ES_AR,
  "es-ES": { ...ES, vacios: { ...ES.vacios, registros: { titulo: "Aquí se guardan tus registros", texto: "Apunta el primero y te muestro en qué se va tu dinero." }, pagos: { titulo: "Apunta una vez lo que pagas cada mes", texto: ES.vacios.pagos.texto } } },
  en: EN,
  "en-GB": EN_GB,
  de: {
    mostrarGota: "Yala IA anzeigen",
    mostrarGotaDetalle: "Das Maskottchen, das dir Tipps gibt und da ist, wenn es noch nichts zu sehen gibt.",
    dice: "Yala IA sagt",
    vacios: {
      registros: { titulo: "Hier landen deine Einträge", texto: "Erfasse den ersten und ich zeige dir, wohin dein Geld geht." },
      presupuestos: { titulo: "Setz ein Limit für das, worauf du achten willst", texto: "Mit einem Budget sage ich dir Bescheid, bevor du es überschreitest." },
      pagos: { titulo: "Erfasse einmal, was du jeden Monat zahlst", texto: "Mit deinen geplanten Zahlungen erinnere ich dich vor jeder Fälligkeit." },
      cuotas: { titulo: "Keine Ratenkäufe", texto: "Wenn du etwas in Raten kaufst, siehst du hier, wie viel jeden Monat dazukommt." },
      metas: { titulo: "Wofür möchtest du sparen?", texto: "Leg ein Ziel an und ich sage dir, wie viel du jeden Monat zurücklegen solltest." },
      grupos: { titulo: "Teile Ausgaben, mit wem du willst", texto: "Ich behalte den Überblick, wer was bezahlt hat." },
      cuentasClaras: { titulo: "Alles ausgeglichen", texto: "In dieser Gruppe schuldet niemand etwas." },
      reportes: { titulo: "Dein erster Bericht kommt mit deinem ersten Monat", texto: "Erfasse diesen Monat und vergleiche ihn hier mit dem nächsten." },
      estadisticas: { titulo: "Noch gibt es nichts zu messen", texto: "Hier siehst du, wie sich dein Saldo entwickelt, sobald du deine erste Ausgabe erfasst." },
    },
  },
  fr: {
    mostrarGota: "Afficher Yala IA",
    mostrarGotaDetalle: "La mascotte qui te donne des conseils et t'accompagne quand il n'y a rien à voir.",
    dice: "Yala IA te dit",
    vacios: {
      registros: { titulo: "Tes enregistrements sont gardés ici", texto: "Note le premier et je te montre où va ton argent." },
      presupuestos: { titulo: "Fixe une limite à ce que tu veux surveiller", texto: "Avec un budget, je te préviens avant que tu le dépasses." },
      pagos: { titulo: "Note une seule fois ce que tu paies chaque mois", texto: "Avec tes paiements planifiés, je te fais un rappel avant chaque échéance." },
      cuotas: { titulo: "Aucun achat en plusieurs fois", texto: "Quand tu paieras un achat en plusieurs fois, tu verras ici combien il ajoute chaque mois." },
      metas: { titulo: "Pour quoi veux-tu épargner ?", texto: "Crée un objectif et je te dis combien mettre de côté chaque mois." },
      grupos: { titulo: "Partage tes dépenses avec qui tu veux", texto: "Je note qui a payé quoi." },
      cuentasClaras: { titulo: "Les comptes sont bons", texto: "Personne ne doit rien dans ce groupe." },
      reportes: { titulo: "Ton premier rapport arrive avec ton premier mois", texto: "Enregistre ce mois-ci et compare-le ici avec le suivant." },
      estadisticas: { titulo: "Rien à mesurer pour l'instant", texto: "Ici, tu verras l'évolution de ton solde dès que tu auras enregistré ta première dépense." },
    },
  },
  it: {
    mostrarGota: "Mostra Yala IA",
    mostrarGotaDetalle: "La mascotte che ti dà consigli e ti fa compagnia quando non c'è nulla da vedere.",
    dice: "Yala IA ti dice",
    vacios: {
      registros: { titulo: "Qui trovi le tue registrazioni", texto: "Annota la prima e ti mostro dove vanno i tuoi soldi." },
      presupuestos: { titulo: "Metti un tetto a ciò che vuoi tenere d'occhio", texto: "Con un budget ti avviso prima che lo superi." },
      pagos: { titulo: "Annota una volta sola ciò che paghi ogni mese", texto: "Con i tuoi pagamenti programmati ti avviso prima di ogni scadenza." },
      cuotas: { titulo: "Nessun acquisto a rate", texto: "Quando comprerai qualcosa a rate, qui vedrai quanto aggiunge ogni mese." },
      metas: { titulo: "Per cosa vuoi risparmiare?", texto: "Crea un obiettivo e ti dico quanto mettere da parte ogni mese." },
      grupos: { titulo: "Dividi le spese con chi vuoi", texto: "Io tengo il conto di chi ha pagato cosa." },
      cuentasClaras: { titulo: "Conti in pari", texto: "Nessuno deve nulla in questo gruppo." },
      reportes: { titulo: "Il tuo primo report arriva con il tuo primo mese", texto: "Registra questo mese e qui lo confronti con il prossimo." },
      estadisticas: { titulo: "Non c'è ancora nulla da misurare", texto: "Qui vedrai come va il tuo saldo quando registrerai la tua prima spesa." },
    },
  },
  ja: {
    mostrarGota: "Yala IAを表示",
    mostrarGotaDetalle: "ヒントを伝えたり、まだ何もない画面で案内したりするマスコットです。",
    dice: "Yala IAからのひとこと",
    vacios: {
      registros: { titulo: "記録はここに保存されます", texto: "最初の記録をつけると、お金の使い道をお見せします。" },
      presupuestos: { titulo: "気になる支出に上限を決めましょう", texto: "予算を作ると、超える前にお知らせします。" },
      pagos: { titulo: "毎月の支払いは一度記録するだけ", texto: "予定支払いを登録すると、期日の前にお知らせします。" },
      cuotas: { titulo: "分割払いの買い物はありません", texto: "分割払いで買い物をすると、毎月いくら加わるかがここに表示されます。" },
      metas: { titulo: "何のために貯めますか？", texto: "目標を作ると、毎月いくら貯めればよいかお伝えします。" },
      grupos: { titulo: "誰とでも費用を割り勘に", texto: "誰が何を払ったかは私が覚えておきます。" },
      cuentasClaras: { titulo: "精算完了", texto: "このグループに貸し借りはありません。" },
      reportes: { titulo: "最初のレポートは最初の1か月で完成します", texto: "今月の分を記録すると、ここで来月と比べられます。" },
      estadisticas: { titulo: "まだ集計するものがありません", texto: "最初の支出を記録すると、ここに残高の推移が表示されます。" },
    },
  },
  nl: {
    mostrarGota: "Yala IA tonen",
    mostrarGotaDetalle: "De mascotte die je tips geeft en je gezelschap houdt als er nog niets te zien is.",
    dice: "Yala IA zegt",
    vacios: {
      registros: { titulo: "Hier staan je boekingen", texto: "Noteer de eerste en ik laat je zien waar je geld naartoe gaat." },
      presupuestos: { titulo: "Stel een limiet in voor wat je in de gaten wilt houden", texto: "Met een budget waarschuw ik je voordat je eroverheen gaat." },
      pagos: { titulo: "Noteer één keer wat je elke maand betaalt", texto: "Met je geplande betalingen herinner ik je voor elke vervaldatum." },
      cuotas: { titulo: "Geen aankopen in termijnen", texto: "Koop je iets in termijnen, dan zie je hier hoeveel er elke maand bij komt." },
      metas: { titulo: "Waar wil je voor sparen?", texto: "Maak een doel en ik vertel je hoeveel je elke maand opzij moet zetten." },
      grupos: { titulo: "Verdeel uitgaven met wie je wilt", texto: "Ik houd bij wie wat heeft betaald." },
      cuentasClaras: { titulo: "Alles is verrekend", texto: "Niemand is iets schuldig in deze groep." },
      reportes: { titulo: "Je eerste rapport komt met je eerste maand", texto: "Registreer deze maand en vergelijk die hier met de volgende." },
      estadisticas: { titulo: "Er valt nog niets te meten", texto: "Hier zie je hoe je saldo ervoor staat zodra je je eerste uitgave registreert." },
    },
  },
  pl: {
    mostrarGota: "Pokazuj Yala IA",
    mostrarGotaDetalle: "Maskotka, która daje wskazówki i dotrzymuje towarzystwa, gdy nie ma jeszcze czego oglądać.",
    dice: "Yala IA mówi",
    vacios: {
      registros: { titulo: "Tu znajdziesz swoje wpisy", texto: "Zapisz pierwszy, a pokażę Ci, na co idą Twoje pieniądze." },
      presupuestos: { titulo: "Ustal limit na to, czego chcesz pilnować", texto: "Z budżetem dam Ci znać, zanim go przekroczysz." },
      pagos: { titulo: "Zapisz raz to, co płacisz co miesiąc", texto: "Dzięki zaplanowanym płatnościom przypomnę Ci przed każdym terminem." },
      cuotas: { titulo: "Brak zakupów na raty", texto: "Gdy kupisz coś na raty, zobaczysz tu, ile dochodzi co miesiąc." },
      metas: { titulo: "Na co chcesz oszczędzać?", texto: "Utwórz cel, a powiem Ci, ile odkładać co miesiąc." },
      grupos: { titulo: "Dziel wydatki, z kim chcesz", texto: "Ja pilnuję, kto za co zapłacił." },
      cuentasClaras: { titulo: "Wszystko rozliczone", texto: "W tej grupie nikt nikomu nic nie jest winien." },
      reportes: { titulo: "Pierwszy raport pojawi się z pierwszym miesiącem", texto: "Zapisz ten miesiąc, a tu porównasz go z następnym." },
      estadisticas: { titulo: "Nie ma jeszcze czego mierzyć", texto: "Tutaj zobaczysz, jak zmienia się Twoje saldo, gdy zapiszesz pierwszy wydatek." },
    },
  },
  pt: PT_BR,
  "pt-BR": PT_BR,
  "pt-PT": {
    mostrarGota: "Mostrar a Yala IA",
    mostrarGotaDetalle: "A mascote que te dá dicas e te faz companhia quando não há nada para ver.",
    dice: "A Yala IA diz",
    vacios: {
      registros: { titulo: "Os teus registos ficam aqui", texto: "Anota o primeiro e mostro-te para onde vai o teu dinheiro." },
      presupuestos: { titulo: "Define um limite para o que queres controlar", texto: "Com um orçamento, aviso-te antes de o ultrapassares." },
      pagos: { titulo: "Anota uma vez o que pagas todos os meses", texto: "Com os teus pagamentos agendados, lembro-te antes de cada vencimento." },
      cuotas: { titulo: "Sem compras a prestações", texto: "Quando comprares algo a prestações, aqui vês quanto soma em cada mês." },
      metas: { titulo: "Para que queres poupar?", texto: "Cria uma meta e digo-te quanto guardar por mês." },
      grupos: { titulo: "Divide despesas com quem quiseres", texto: "Eu tomo nota de quem pagou o quê." },
      cuentasClaras: { titulo: "Contas claras", texto: "Ninguém deve nada neste grupo." },
      reportes: { titulo: "O teu primeiro relatório sai com o teu primeiro mês", texto: "Regista este mês e compara-o aqui com o seguinte." },
      estadisticas: { titulo: "Ainda não há nada para medir", texto: "Aqui vais ver como está o teu saldo quando registares a tua primeira despesa." },
    },
  },
  "zh-Hans": {
    mostrarGota: "显示 Yala IA",
    mostrarGotaDetalle: "这个吉祥物会给你建议，也会在页面还没有内容时陪着你。",
    dice: "Yala IA 对你说",
    vacios: {
      registros: { titulo: "你的记录都在这里", texto: "记下第一笔，我来告诉你钱都花在哪里。" },
      presupuestos: { titulo: "给想控制的支出设个上限", texto: "有了预算，我会在你超支之前提醒你。" },
      pagos: { titulo: "每月要付的钱，记一次就好", texto: "添加计划付款后，我会在每次到期前提醒你。" },
      cuotas: { titulo: "没有分期购物", texto: "分期购物后，你会在这里看到每个月增加多少。" },
      metas: { titulo: "你想为什么存钱？", texto: "创建一个目标，我来告诉你每个月该存多少。" },
      grupos: { titulo: "和任何人分摊费用", texto: "谁付了什么，由我来记。" },
      cuentasClaras: { titulo: "账已结清", texto: "这个群组里没有人欠钱。" },
      reportes: { titulo: "记满第一个月，就有第一份报告", texto: "记录这个月的收支，之后在这里和下个月对比。" },
      estadisticas: { titulo: "还没有可统计的内容", texto: "记录第一笔支出后，你会在这里看到余额的变化。" },
    },
  },
};

export const tMascota = deArea(TEXTOS);
